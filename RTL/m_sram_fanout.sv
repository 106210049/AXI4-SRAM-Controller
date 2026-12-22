import axi_sram_pkg::*;

module m_sram_fanout #(
    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
)(
    sram_if.sram sram_if,

    // ============================================================================
    // Issue / bank-select inputs (from m_bank_arb)
    // ============================================================================
    input logic                         i_w_wr_issue    ,
    input logic                         i_w_rd_issue    ,
    input logic [PARA_BANK_WD-1:0]      i_bank_sel_wr   ,
    input logic [PARA_BANK_WD-1:0]      i_bank_sel_rd   ,

    // ============================================================================
    // Unpacked fields (from m_vlsi_fifopack)
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_wr_addr_field,
    input logic [PARA_DATA_WD-1:0] i_wr_wdata_field,
    input logic [PARA_STRB_WD-1:0] i_wr_wstrb_field,
    input logic                    i_wr_err_field,

    input logic [PARA_ADDR_WD-1:0] i_rd_addr_field,
    input logic [PARA_ID_WD-1:0]   i_rd_id_field,
    input logic                    i_rd_err_field,
    input logic                    i_rd_last_field,

    // ============================================================================
    // Read pipeline register outputs (consumed by m_bank_arb)
    // ============================================================================
    output logic                    o_reg_rd_pending,
    output logic                    o_reg_wr_pending,
    // ============================================================================
    // Read pipeline register outputs (consumed by m_axi_fifopack)
    // ============================================================================
    output logic [PARA_ID_WD-1:0]   o_reg_rd_id_d,
    output logic                    o_reg_rd_last_d,
    output logic                    o_reg_rd_err_d,
    output logic [PARA_BANK_WD-1:0] o_reg_rd_bank_d
);
    // ============================================================================
    // Per-Bank SRAM Fan-Out
    // ============================================================================
    // typedef enum logic {
    //     SRAM_IDLE,
    //     SRAM_RMW_WRITE
    // } rmw_state_t;
    // rmw_state_t current_rmw_state, next_rmw_state;
    logic [PARA_ADDR_WD-1:0] rmw_addr;
    logic [PARA_DATA_WD-1:0] rmw_wdata;
    logic [PARA_STRB_WD-1:0] rmw_wstrb;
    logic [PARA_DATA_WD-1:0] rmw_byte_mask;
    logic [PARA_DATA_WD-1:0] rmw_merged_wdata;
    logic [PARA_STRB_WD-1:0] merge_wstrb;
    logic [PARA_DATA_WD-1:0] merge_wdata;
    logic [PARA_BANK_WD-1:0] rmw_bank;
    logic partial_write;
    logic writeback_asserted;

    assign partial_write = i_w_wr_issue & ~i_wr_err_field &
                           (|i_wr_wstrb_field) & ~(&i_wr_wstrb_field);
  

    always_comb begin
        merge_wstrb = o_reg_wr_pending ? rmw_wstrb : i_wr_wstrb_field;
        merge_wdata = o_reg_wr_pending ? rmw_wdata : i_wr_wdata_field;
        rmw_byte_mask = '0;
        for (int lane = 0; lane < PARA_STRB_WD; lane++)
            rmw_byte_mask[lane*8 +: 8] = {8{merge_wstrb[lane]}};
    end
    assign rmw_merged_wdata =
        (sram_if.i_sram_rdata[rmw_bank] & ~rmw_byte_mask) |
        (merge_wdata & rmw_byte_mask);

    

    assign o_reg_wr_pending = writeback_asserted;

    always_ff @(posedge sram_if.i_clk or negedge sram_if.i_rst_n) begin
        if (!sram_if.i_rst_n) begin
            writeback_asserted <= 1'b0;
            rmw_addr  <= '0;
            rmw_wdata <= '0;
            rmw_wstrb <= '0;
            rmw_bank  <= '0;
        end else begin
            writeback_asserted <= 1'b0;

            if (!writeback_asserted && partial_write) begin
                writeback_asserted <= 1'b1;
                rmw_addr  <= i_wr_addr_field;
                rmw_wdata <= i_wr_wdata_field;
                rmw_wstrb <= i_wr_wstrb_field;
                rmw_bank  <= i_bank_sel_wr;
            end
        end
    end

    
    always_comb begin 
        for (int k = 0; k < PARA_NUM_BANKS; k++) begin
            if (writeback_asserted) begin
                sram_if.o_sram_we[k]    = (rmw_bank == PARA_BANK_WD'(k));
                sram_if.o_sram_oe[k]    = 1'b0;
                sram_if.o_sram_wdata[k] = rmw_merged_wdata;
                sram_if.o_sram_wstrb[k] = '1;
                sram_if.o_sram_addr[k]  =
                    (rmw_bank == PARA_BANK_WD'(k)) ? rmw_addr : '0;
            end
            else begin
                sram_if.o_sram_we[k] =
                    i_w_wr_issue & ~i_wr_err_field &
                    (i_bank_sel_wr == PARA_BANK_WD'(k)) &
                    (&i_wr_wstrb_field);
                sram_if.o_sram_oe[k] =
                    (i_w_rd_issue & ~i_rd_err_field &
                    (i_bank_sel_rd == PARA_BANK_WD'(k))) |
                    (partial_write & (i_bank_sel_wr == PARA_BANK_WD'(k)));
                sram_if.o_sram_wdata[k] = i_wr_wdata_field;
                sram_if.o_sram_wstrb[k] = i_wr_wstrb_field;
                sram_if.o_sram_addr[k] =
                    (partial_write && (i_bank_sel_wr == PARA_BANK_WD'(k))) ?
                    i_wr_addr_field :
                    (sram_if.o_sram_we[k] ? i_wr_addr_field :
                    (sram_if.o_sram_oe[k] ? i_rd_addr_field : '0));
            end
        end
    end

    always_ff @(posedge sram_if.i_clk or negedge sram_if.i_rst_n) begin
        if (!sram_if.i_rst_n) begin
            o_reg_rd_pending <= 1'b0;
            o_reg_rd_id_d    <= '0;
            o_reg_rd_last_d  <= 1'b0;
            o_reg_rd_err_d   <= 1'b0;
            o_reg_rd_bank_d  <= '0;
        end else    begin
            o_reg_rd_pending <= i_w_rd_issue;
            if(i_w_rd_issue) begin
                o_reg_rd_id_d    <= i_rd_id_field;
                o_reg_rd_last_d  <= i_rd_last_field;
                o_reg_rd_err_d   <= i_rd_err_field;
                o_reg_rd_bank_d  <= i_bank_sel_rd;
            end
        end
    end

endmodule: m_sram_fanout