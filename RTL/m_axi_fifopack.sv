`timescale 1ns/1ps

import axi_sram_pkg::*;
module m_axi_fifopack #(
    parameter int PARA_BANK_WD =
        (PARA_NUM_BANKS <= 1) ? 1 : $clog2(PARA_NUM_BANKS)
)(
    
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
    // FIFO Data Outputs (to unpack)
    // ============================================================================
    input logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] i_awfifo_data_out, // {last, err, id, addr}
    input logic [PARA_DATA_WD+PARA_STRB_WD-1:0] i_wfifo_data_out, // {wstrb, wdata}
    input logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] i_arfifo_data_out, // {last, err, id, addr}
    input logic [PARA_DATA_WD+PARA_ID_WD+3-1:0] i_rfifo_data_out, // {id, resp, rdata, last}
    input logic [PARA_ID_WD+2-1:0]              i_bfifo_data_out, // {id, resp}
    // ============================================================================
    // SRAM Read Data Input (one word per bank) + selected-bank index
    // ============================================================================
    input logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0]  i_sram_rdata,
    // ============================================================================
    // Latched read-response fields (from m_vlsi_sram_fanout's pipeline reg)
    // ============================================================================
    input logic [PARA_ID_WD-1:0]        i_reg_rd_id_d,
    input logic                         i_reg_rd_last_d,
    input logic                         i_reg_rd_err_d,
    input logic [PARA_BANK_WD-1:0]      i_reg_rd_bank_d,

    // ============================================================================
    // FIFO Control/Data Outputs
    // ============================================================================
    output logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] o_awfifo_data_in, // {last, err, id, addr}
    output logic [PARA_DATA_WD+PARA_STRB_WD-1:0] o_wfifo_data_in, // {wstrb, wdata}
    output logic [PARA_ADDR_WD+PARA_ID_WD+2-1:0] o_arfifo_data_in, // {last, err, id, addr}
    output logic [PARA_DATA_WD+PARA_ID_WD+3-1:0] o_rfifo_data_in, // {id, resp, rdata, last}
    output logic [PARA_ID_WD+2-1:0]              o_bfifo_data_in, // {id, resp}
    // ============================================================================
    // Unpacked fields (consumed by m_vlsi_bank_arb / m_vlsi_sram_fanout)
    // ============================================================================
    output logic [PARA_ADDR_WD-1:0] o_wr_addr_field,
    output logic [PARA_DATA_WD-1:0] o_wr_wdata_field,
    output logic [PARA_STRB_WD-1:0] o_wr_wstrb_field,
    output logic                    o_wr_last_field,
    output logic                    o_wr_err_field,

    output logic [PARA_ADDR_WD-1:0] o_rd_addr_field,
    output logic [PARA_ID_WD-1:0]   o_rd_id_field,
    output logic                    o_rd_last_field,
    output logic                    o_rd_err_field,

    // ============================================================================
    // AXI Outputs
    // ============================================================================
    axi_if.axi axi_if

);
    logic [PARA_ID_WD-1:0] wr_id_field;

    // ============================================================================
    // AW/AR FIFO Packing: {last, err, id, addr}
    // ============================================================================
    assign o_awfifo_data_in = {i_axlast_wr, i_axerr_wr, i_axid_wr, i_axaddr_wr};
    assign o_arfifo_data_in = {i_axlast_rd, i_axerr_rd, i_axid_rd, i_axaddr_rd};
    // ============================================================================
    // W FIFO Packing: {wstrb, wdata}
    // ============================================================================
    assign o_wfifo_data_in = {i_axwstrb_wr, i_axwdata_wr};
    // ============================================================================
    // R/B FIFO Packing (BRESP/RRESP become SLVERR when the AXFSM flagged the
    // burst's start address as misaligned/oversized instead of being hardwired
    // to OKAY).
    // ============================================================================
    assign o_rfifo_data_in = {
        i_reg_rd_id_d,
        (i_reg_rd_err_d ? RESP_SLVERR : RESP_OKAY),
        i_sram_rdata[i_reg_rd_bank_d],
        i_reg_rd_last_d
    }; // {id, resp, rdata, last}

    assign o_bfifo_data_in = {
        wr_id_field,
        (o_wr_err_field ? RESP_SLVERR : RESP_OKAY)
    }; // {id, resp}


    // ============================================================================
    // AW/AR FIFO Unpacking: {last, err, id, addr}
    // ============================================================================
    assign o_wr_addr_field = i_awfifo_data_out[PARA_ADDR_WD-1:0];
    assign wr_id_field     = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD];
    assign o_wr_err_field  = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];
    assign o_wr_last_field = i_awfifo_data_out[PARA_ADDR_WD+PARA_ID_WD+1];

    assign o_rd_addr_field = i_arfifo_data_out[PARA_ADDR_WD-1:0];
    assign o_rd_id_field   = i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD-1:PARA_ADDR_WD];
    assign o_rd_err_field  = i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD];
    assign o_rd_last_field = i_arfifo_data_out[PARA_ADDR_WD+PARA_ID_WD+1];

    assign o_wr_wdata_field = i_wfifo_data_out[PARA_DATA_WD-1:0];
    assign o_wr_wstrb_field = i_wfifo_data_out[PARA_DATA_WD+PARA_STRB_WD-1:PARA_DATA_WD];

    // ============================================================================
    // AXI R/B Channel Output Unpacking
    // ============================================================================
    assign axi_if.o_rid    = i_rfifo_data_out[PARA_DATA_WD+PARA_ID_WD+2:PARA_DATA_WD+3];
    assign axi_if.o_rdata  = i_rfifo_data_out[PARA_DATA_WD:1];
    assign axi_if.o_rresp  = aresp_t'(i_rfifo_data_out[PARA_DATA_WD+2:PARA_DATA_WD+1]);
    assign axi_if.o_rlast  = i_rfifo_data_out[0];

    assign axi_if.o_bid    = i_bfifo_data_out[PARA_ID_WD+1:2];
    assign axi_if.o_bresp  = aresp_t'(i_bfifo_data_out[1:0]);
endmodule: m_axi_fifopack