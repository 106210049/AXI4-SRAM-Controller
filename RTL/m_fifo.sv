`timescale 1ns/1ps

import axi_sram_pkg::*;

module m_fifo #(
    parameter int PARA_FIFO_DATA_WD = 32,
    parameter int PARA_FIFO_DEPTH   = 4
)(
    // ============================================================================
    // Global Signals
    // ============================================================================
    input  logic                         i_clk,
    input  logic                         i_rst_n,

    // ============================================================================
    // Write Port
    // ============================================================================
    input  logic                         i_push,
    input  logic [PARA_FIFO_DATA_WD-1:0] i_data,

    // ============================================================================
    // Read Port
    // ============================================================================
    input  logic                         i_pop,
    output logic [PARA_FIFO_DATA_WD-1:0] o_data,

    // ============================================================================
    // Status Signals
    // ============================================================================
    output logic                         o_full,
    output logic                         o_empty
);

    // ============================================================================
    // Parameters
    // ============================================================================

    localparam int PARA_DEPTH_SIZE = (1 << PARA_FIFO_DEPTH);

    // ============================================================================
    // Memory
    // ============================================================================

    logic [PARA_FIFO_DATA_WD-1:0] fifo_mem [PARA_DEPTH_SIZE-1:0];

    logic [PARA_FIFO_DEPTH:0] wr_ptr;
    logic [PARA_FIFO_DEPTH:0] rd_ptr;

    logic push_en;
    logic pop_en;

    // ============================================================================
    // Push/Pop Enable
    // ============================================================================

    assign push_en = i_push & ~o_full;
    assign pop_en  = i_pop  & ~o_empty;

    // ============================================================================
    // Write Pointer
    // ============================================================================

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n)
            wr_ptr <= '0;
        else if (push_en)
            wr_ptr <= wr_ptr + 1'b1;
    end

    // ============================================================================
    // Read Pointer
    // ============================================================================

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n)
            rd_ptr <= '0;
        else if (pop_en)
            rd_ptr <= rd_ptr + 1'b1;
    end

    // ============================================================================
    // Write Memory
    // ============================================================================

    integer mem_index;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            for (mem_index = 0; mem_index < PARA_DEPTH_SIZE; mem_index = mem_index + 1)
                fifo_mem[mem_index] <= '0;
        end else if (push_en) begin
            fifo_mem[wr_ptr[PARA_FIFO_DEPTH-1:0]] <= i_data;
        end
    end

    // ============================================================================
    // Read Memory
    // ============================================================================

    assign o_data = fifo_mem[rd_ptr[PARA_FIFO_DEPTH-1:0]];

    // ============================================================================
    // Full / Empty
    // ============================================================================

    assign o_full =
        (wr_ptr[PARA_FIFO_DEPTH-1:0] ==
         rd_ptr[PARA_FIFO_DEPTH-1:0]) &&
        (wr_ptr[PARA_FIFO_DEPTH] !=
         rd_ptr[PARA_FIFO_DEPTH]);

    assign o_empty =
        (wr_ptr[PARA_FIFO_DEPTH-1:0] ==
         rd_ptr[PARA_FIFO_DEPTH-1:0]) &&
        (wr_ptr[PARA_FIFO_DEPTH] ==
         rd_ptr[PARA_FIFO_DEPTH]);

endmodule: m_fifo