`timescale 1ns/1ps

import axi_sram_pkg::*;

module m_sram_misc (
    // ============================================================================
    // Arbiter Result Inputs
    // ============================================================================
    input logic  i_grant_write,
    input logic  i_grant_read,

    // ============================================================================
    // AXFSM Outputs (for AW/AR FIFO input packing)
    // ============================================================================
    input logic [PARA_ADDR_WD-1:0] i_axaddr_wr,
    input logic [PARA_ID_WD-1:0]   i_axid_wr,
    input logic                    i_axlast_wr,
    input logic                    i_axerr_wr,

    input logic [PARA_DATA_WD-1:0] i_axwdata_wr,
    input logic [PARA_STRB_WD-1:0] i_axwstrb_wr,
    
    input logic [PARA_ADDR_WD-1:0] i_axaddr_rd,
    input logic [PARA_ID_WD-1:0]   i_axid_rd,
    input logic                    i_axlast_rd,
    input logic                    i_axerr_rd, 
    
    // ============================================================================
    // FIFO Status Inputs
    // ============================================================================
    input logic i_awfifo_empty,

    input logic i_wfifo_empty,
    input logic i_wfifo_full,

    input logic i_arfifo_empty,

    input logic i_rfifo_empty,
    input logic i_rfifo_full,

    input logic i_bfifo_empty,
    input logic i_bfifo_full,

    // ============================================================================
    // FIFO Data Outputs (to unpack)
    // ============================================================================
    input logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] i_awfifo_data_out, // {last, err, id, addr}
    input logic [PARA_DATA_WD+PARA_STRB_WD-1:0] i_wfifo_data_out, // {wstrb, wdata}
    input logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] i_arfifo_data_out, // {last, err, id, addr}
    input logic [PARA_DATA_WD+PARA_ID_WD+3-1:0] i_rfifo_data_out, // {id, resp, rdata, last}
    input logic [PARA_ID_WD+2-1:0]              i_bfifo_data_out, // {id, resp}

    // ============================================================================
    // SRAM Interface
    // ============================================================================
    sram_if.sram sram_if,

    // ============================================================================
    // FIFO Packing / Unpacking Outputs
    // ============================================================================
    output logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] o_awfifo_data_in,
    output logic [PARA_DATA_WD+PARA_STRB_WD-1:0] o_wfifo_data_in,
    output logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] o_arfifo_data_in,
    output logic [PARA_DATA_WD+PARA_ID_WD+3-1:0] o_rfifo_data_in,
    output logic [PARA_ID_WD+2-1:0]              o_bfifo_data_in,

    // ============================================================================
    // FIFO Control Outputs
    // ============================================================================
    output logic o_awfifo_pop,
    output logic o_wfifo_push,
    output logic o_wfifo_pop,
    output logic o_arfifo_pop,
    output logic o_rfifo_push,
    output logic o_rfifo_pop,
    output logic o_bfifo_push,
    output logic o_bfifo_pop,

    // ============================================================================
    // Arbiter Request Outputs
    // ============================================================================
    output logic o_req_write,
    output logic o_req_read,

    // ============================================================================
    // AXI Side Handshake Inputs
    // ============================================================================
    axi_if.axi axi_if
);

    localparam PARA_BANK_WD = (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS);

    logic [PARA_ADDR_WD-1:0] wr_addr_field;
    logic [PARA_DATA_WD-1:0] wr_wdata_field;
    logic [PARA_STRB_WD-1:0] wr_wstrb_field;
    logic                    wr_last_field;
    logic                    wr_err_field;

    logic [PARA_ADDR_WD-1:0] rd_addr_field;
    logic [PARA_ID_WD-1:0]   rd_id_field;
    logic                    rd_last_field;
    logic                    rd_err_field;

    logic reg_rd_pending;
    logic reg_wr_pending;
    logic [PARA_ID_WD-1:0]   reg_rd_id_d;
    logic                    reg_rd_last_d;
    logic                    reg_rd_err_d;
    logic [PARA_BANK_WD-1:0] reg_rd_bank_d;

    logic w_wr_issue;
    logic w_rd_issue;
    logic [PARA_BANK_WD-1:0] bank_sel_wr;
    logic [PARA_BANK_WD-1:0] bank_sel_rd;

    m_bank_arb u_m_bank_arb (
        .axi_if(axi_if),

        .i_grant_write(i_grant_write),
        .i_grant_read(i_grant_read),

        .i_awfifo_empty(i_awfifo_empty),

        .i_wfifo_empty(i_wfifo_empty),
        .i_wfifo_full(i_wfifo_full),

        .i_arfifo_empty(i_arfifo_empty),

        .i_rfifo_empty(i_rfifo_empty),
        .i_rfifo_full(i_rfifo_full),

        .i_bfifo_empty(i_bfifo_empty),
        .i_bfifo_full(i_bfifo_full),

        .i_wr_addr_field(wr_addr_field),
        .i_rd_addr_field(rd_addr_field),
        .i_wr_last_field(wr_last_field),
        .i_reg_rd_pending(reg_rd_pending),
        .i_reg_wr_pending(reg_wr_pending),

        .o_awfifo_pop(o_awfifo_pop),
        .o_wfifo_push(o_wfifo_push),
        .o_wfifo_pop(o_wfifo_pop),
        .o_arfifo_pop(o_arfifo_pop),
        .o_rfifo_push(o_rfifo_push),
        .o_rfifo_pop(o_rfifo_pop),
        .o_bfifo_push(o_bfifo_push),
        .o_bfifo_pop(o_bfifo_pop),

        .o_req_write(o_req_write),
        .o_req_read(o_req_read),

        .o_bank_sel_wr(bank_sel_wr),
        .o_bank_sel_rd(bank_sel_rd),
        .o_w_wr_issue(w_wr_issue),
        .o_w_rd_issue(w_rd_issue)
    );

    m_axi_fifopack u_m_axi_fifopack (
        .axi_if(axi_if),

        .i_axaddr_wr(i_axaddr_wr),
        .i_axid_wr(i_axid_wr),
        .i_axlast_wr(i_axlast_wr),
        .i_axerr_wr(i_axerr_wr),

        .i_axwdata_wr(i_axwdata_wr),
        .i_axwstrb_wr(i_axwstrb_wr),

        .i_axaddr_rd(i_axaddr_rd),
        .i_axid_rd(i_axid_rd),
        .i_axlast_rd(i_axlast_rd),
        .i_axerr_rd(i_axerr_rd),

        .i_awfifo_data_out(i_awfifo_data_out),
        .i_wfifo_data_out(i_wfifo_data_out),
        .i_arfifo_data_out(i_arfifo_data_out),
        .i_rfifo_data_out(i_rfifo_data_out),
        .i_bfifo_data_out(i_bfifo_data_out),

        .i_sram_rdata(sram_if.i_sram_rdata),
        .i_reg_rd_id_d(reg_rd_id_d),
        .i_reg_rd_last_d(reg_rd_last_d),
        .i_reg_rd_err_d(reg_rd_err_d),
        .i_reg_rd_bank_d(reg_rd_bank_d),

        .o_awfifo_data_in(o_awfifo_data_in),
        .o_wfifo_data_in(o_wfifo_data_in),
        .o_arfifo_data_in(o_arfifo_data_in),
        .o_rfifo_data_in(o_rfifo_data_in),
        .o_bfifo_data_in(o_bfifo_data_in),

        .o_wr_addr_field(wr_addr_field),
        .o_wr_wdata_field(wr_wdata_field),
        .o_wr_wstrb_field(wr_wstrb_field),
        .o_wr_last_field(wr_last_field),
        .o_wr_err_field(wr_err_field),
        .o_rd_addr_field(rd_addr_field),
        .o_rd_id_field(rd_id_field),
        .o_rd_last_field(rd_last_field),
        .o_rd_err_field(rd_err_field)
    );

    m_sram_fanout u_m_sram_fanout (
        .sram_if(sram_if),

        .i_w_wr_issue(w_wr_issue),
        .i_w_rd_issue(w_rd_issue),
        .i_bank_sel_wr(bank_sel_wr),
        .i_bank_sel_rd(bank_sel_rd),

        .i_wr_addr_field(wr_addr_field),
        .i_wr_wdata_field(wr_wdata_field),
        .i_wr_wstrb_field(wr_wstrb_field),
        .i_wr_err_field(wr_err_field),
        .i_rd_addr_field(rd_addr_field),
        .i_rd_id_field(rd_id_field),
        .i_rd_err_field(rd_err_field),
        .i_rd_last_field(rd_last_field),

        .o_reg_rd_pending(reg_rd_pending),
        .o_reg_wr_pending(reg_wr_pending),
        .o_reg_rd_id_d(reg_rd_id_d),
        .o_reg_rd_last_d(reg_rd_last_d),
        .o_reg_rd_err_d(reg_rd_err_d),
        .o_reg_rd_bank_d(reg_rd_bank_d)
    );
endmodule: m_sram_misc