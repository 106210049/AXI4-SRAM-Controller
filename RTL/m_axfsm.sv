`timescale 1ns / 1ps

import axi_sram_pkg::*;

module m_axfsm (
    input logic                     i_clk           ,
    input logic                     i_rst_n         ,
    // ============================================================================
    // AXI Address Channel (AX) — shared for AW and AR
    // ============================================================================
    input  logic [PARA_ADDR_WD-1:0] i_axaddr        ,
    input  logic                    i_axvalid       ,
    output logic                    o_axready       ,
    input  aburst_t                 i_axburst       ,
    input  logic [PARA_LEN_WD-1:0]  i_axlen         ,
    input  logic [PARA_ID_WD-1:0]   i_axid          ,
    // AxSIZE: encodes bytes/beat as 2**i_axsize. Narrow transfers (i_axsize <
    // log2(PARA_DATA_WD/8)) are supported; the address stride and WRAP mask
    // both follow the requested size instead of the fixed full-bus width.
    input  asize_t                  i_axsize        ,

    // ============================================================================
    // FIFO Status (for AXREADY generation)
    // ============================================================================
    input  logic                    i_fifo_not_full ,

    // ============================================================================
    // Outputs to FIFO / Downstream Logic
    // ============================================================================
    output logic [PARA_ADDR_WD-1:0] o_axaddr_out    ,
    output logic                    o_push_fifo     ,
    output logic [PARA_ID_WD-1:0]   o_id            ,
    output logic                    o_last          ,
    // Latched once at the AX handshake and held for the whole burst: set when
    // the starting address is not aligned to 2**i_axsize, or i_axsize itself
    // requests more bytes/beat than the bus can carry. Downstream (sram_misc)
    // turns this into SLVERR on B/R instead of the hardwired OKAY.
    output logic                    o_err
);

    typedef enum logic {
        S_IDLE,
        S_ADDR
    } state_t;

    // ============================================================================
    // Signal Declarations
    // ============================================================================
    // State registers
    logic                       current_state   ;
    logic                       next_state      ;
    logic                       ready           ;
    // Address counter
    // One bit wider than i_axlen: a 256-beat burst (i_axlen == PARA_LEN_WD{1} == 255)
    // needs to hold beat count 256, which overflows a PARA_LEN_WD-wide register.
    logic [PARA_LEN_WD:0]       reg_cnt_addr    ;
    logic                       cnt_addr_done   ;

    // Burst type register
    aburst_t                    reg_axburst     ;

    // Burst address register (for subsequent beats)
    logic [PARA_ADDR_WD-1:0]    reg_axaddr      ;

    // AXID register
    logic [PARA_ID_WD-1:0]      reg_id          ;
    // AXLEN register
    logic [PARA_LEN_WD-1:0]     reg_len         ;

    // AxSIZE register and derived per-beat byte stride (2**size)
    asize_t                     reg_axsize      ;
    logic [PARA_ADDR_WD-1:0]    size_bytes      ;

    // Error (misaligned start address / oversized AxSIZE), latched for the burst
    logic                       reg_err         ;
    logic                       err_calc        ;
    logic [PARA_ADDR_WD-1:0]    axsize_in_bytes ;
    logic [PARA_ADDR_WD-1:0]    axsize_in_mask  ;

    // Burst address calculation wires
    logic [PARA_ADDR_WD-1:0]    addr_fixed      ;
    logic [PARA_ADDR_WD-1:0]    addr_incr       ;
    logic [PARA_ADDR_WD-1:0]    addr_wrap       ;
    logic [PARA_ADDR_WD-1:0]    addr_calc       ;

    // Handshake detect (combinational)
    logic                       handshake       ;

    // Beat emit control: one beat is emitted only when FIFO can accept it.
    logic                       beat_fire       ;

    // 2**reg_axsize, computed as a shift so PARA_ADDR_WD-bit arithmetic below
    // (addr_incr/addr_wrap) always sees a same-width operand.
    assign size_bytes = {{(PARA_ADDR_WD - 1) {1'b0}}, 1'b1} << reg_axsize;

    // ============================================================================
    // Alignment / Oversize Error (Combinational at handshake, latched for burst)
    // ============================================================================
    // A beat's start address must be a multiple of 2**AxSIZE, and AxSIZE itself
    // must not request more bytes/beat than the bus width provides. INCR/WRAP
    // beats after the first stay aligned automatically (address always advances
    // by a multiple of 2**size), so checking once at the handshake is enough.
    assign axsize_in_bytes = {{(PARA_ADDR_WD - 1) {1'b0}}, 1'b1} << i_axsize;
    assign axsize_in_mask = axsize_in_bytes - 1'b1;

    assign err_calc =   (axsize_in_bytes > PARA_DATA_WD/8) |
                        ((i_axaddr & axsize_in_mask) != {PARA_ADDR_WD{1'b0}});


     // ============================================================================
    // Handshake Detection (Combinational)
    // ============================================================================
    assign handshake = i_axvalid & o_axready;

    // Emit beats only in S_ADDR, and only when FIFO can accept.
    // The first beat is emitted in the cycle after AX handshake (original behavior).
    assign beat_fire = (~ready) & (~cnt_addr_done) & i_fifo_not_full;

    // ============================================================================
    // State Register (Sequential)
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) current_state <= S_IDLE;
        else current_state <= next_state;
    end

    // ============================================================================
    // FSM State Transition Logic (Combinational)
    // ============================================================================
    always_comb begin
        next_state = current_state;
        ready      = 1'b0;
        case (current_state)
            S_IDLE: begin
                next_state = (handshake) ? S_ADDR : S_IDLE;
                ready      = 1'b1;
            end
            S_ADDR: begin
                next_state = (cnt_addr_done) ? S_IDLE : S_ADDR;
                ready      = 1'b0;
            end
            default: begin
                next_state = S_IDLE;
                ready      = 1'b1;
            end
        endcase
    end

    
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) reg_err <= 1'b0;
        else if (handshake) reg_err <= err_calc;
    end

    // ============================================================================
    // Burst Type Register
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
      	if (!i_rst_n) reg_axburst <= FIXED;  // default FIXED
        else if (handshake) reg_axburst <= i_axburst;
    end

    // ============================================================================
    // AxSIZE Register / Byte Stride
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
      if (!i_rst_n) reg_axsize <= ASIZE_BYTE;
        else if (handshake) reg_axsize <= i_axsize;
    end

    // ============================================================================
    // AXID Register
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) reg_id <= {PARA_ID_WD{1'b0}};
        else if (handshake) reg_id <= i_axid;
    end

    // ============================================================================
    // AXLEN Register
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) reg_len <= {PARA_LEN_WD{1'b0}};
        else if (handshake) reg_len <= i_axlen;
    end

    // ============================================================================
    // Address Counter Logic
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) reg_cnt_addr <= {(PARA_LEN_WD + 1) {1'b0}};
        else if (handshake) reg_cnt_addr <= {1'b0, i_axlen} + 1'b1;
        else if (beat_fire)
            reg_cnt_addr <= reg_cnt_addr - 1'b1;
    end

    // assign cnt_addr_done = (reg_cnt_addr == {(PARA_LEN_WD + 1) {1'b0}});
    assign cnt_addr_done = ~(|reg_cnt_addr);

    // ============================================================================
    // Burst Address Calculation
    // ============================================================================
    logic [PARA_ADDR_WD-1:0]    wrap_mask;
    logic [PARA_ADDR_WD-1:0]    wrap_base;
    logic [PARA_ADDR_WD-1:0]    start_addr;
    // ============================================================================
    // ADDR Input Register
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) start_addr <= {PARA_ADDR_WD{1'b0}};
        else if (handshake) start_addr <= i_axaddr;
    end

    assign wrap_mask = (size_bytes << $clog2(reg_len+1)) - 1;
    assign wrap_base = start_addr & (~wrap_mask);

    // internal_address <= wrap_base | ((internal_address + size_bytes) & wrap_mask);
    assign addr_fixed = reg_axaddr;
    assign addr_incr = reg_axaddr + size_bytes;
    assign addr_wrap = wrap_base | ((reg_axaddr + size_bytes) & wrap_mask);

    assign addr_calc =  (reg_axburst == 2'b00) ? addr_fixed :
                        (reg_axburst == 2'b01) ? addr_incr  :
                        addr_wrap;
    // ============================================================================
    // Address Register
    // ============================================================================
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) reg_axaddr <= {PARA_ADDR_WD{1'b0}};
        else if (handshake) reg_axaddr <= i_axaddr;
        else if (beat_fire) reg_axaddr <= addr_calc;
    end

    // ============================================================================
    // AXREADY Logic
    // ============================================================================
    // Keep READY combinational with true accept capability so VALID&READY
    // always matches a transfer the FSM will actually capture this cycle.
    assign o_axready    = (ready) & i_fifo_not_full;

    // ============================================================================
    // Output Assignments
    // On handshake cycle: output i_axaddr/i_aid directly (combinational)
    // so FIFO captures correct data on the clock edge.
    // During burst: output reg_axaddr/reg_id.
    // ============================================================================
    assign o_axaddr_out = reg_axaddr;
    assign o_push_fifo  = beat_fire;
    assign o_id         = reg_id;
    assign o_last       = beat_fire & (reg_cnt_addr == {{PARA_LEN_WD{1'b0}}, 1'b1});
    assign o_err        = reg_err;

endmodule: m_axfsm