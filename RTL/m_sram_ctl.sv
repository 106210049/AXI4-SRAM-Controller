`timescale 1ns/1ps

import axi_sram_pkg::*;

module m_sram_ctl (
    input  logic i_clk,
    input  logic i_rst_n,

    input  logic [PARA_ADDR_WD-1:0] i_awaddr,
    input  logic                    i_awvalid,
    output logic                    o_awready,
    input  logic [1:0]              i_awburst,
    input  logic [PARA_LEN_WD-1:0]  i_awlen,
    input  logic [PARA_ID_WD-1:0]   i_awid,
    input  logic [2:0]              i_awsize,

    input  logic [PARA_DATA_WD-1:0] i_wdata,
    input  logic [PARA_STRB_WD-1:0] i_wstrb,
    input  logic                    i_wvalid,
    output logic                    o_wready,
    input  logic                    i_wlast,

    output logic [PARA_ID_WD-1:0] o_bid,
    output logic [1:0]            o_bresp,
    output logic                  o_bvalid,
    input  logic                  i_bready,

    input  logic [PARA_ADDR_WD-1:0] i_araddr,
    input  logic                    i_arvalid,
    output logic                    o_arready,
    input  logic [1:0]              i_arburst,
    input  logic [PARA_LEN_WD-1:0]  i_arlen,
    input  logic [PARA_ID_WD-1:0]   i_arid,
    input  logic [2:0]              i_arsize,

    output logic [PARA_ID_WD-1:0] o_rid,
    output logic [PARA_DATA_WD-1:0] o_rdata,
    output logic [1:0]              o_rresp,
    output logic                    o_rvalid,
    output logic                    o_rlast,
    input  logic                    i_rready,

    output logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] o_sram_addr,
    output logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] o_sram_wdata,
    output logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0] o_sram_wstrb,
    output logic [PARA_NUM_BANKS-1:0]                    o_sram_we,
    output logic [PARA_NUM_BANKS-1:0]                    o_sram_oe,
    input  logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] i_sram_rdata
);

    localparam int PARA_FIFO_PTR_WD =
        (PARA_FIFO_DEPTH <= 2) ? 1 : $clog2(PARA_FIFO_DEPTH);
    localparam int PARA_AX_ENTRY_WD =
        PARA_ADDR_WD + PARA_ID_WD + 2;
    localparam int PARA_W_ENTRY_WD =
        PARA_DATA_WD + PARA_STRB_WD;
    localparam int PARA_R_ENTRY_WD =
        PARA_DATA_WD + PARA_ID_WD + 3;

    axi_if u_axi_if (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n)
    );

    sram_if u_sram_if (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n)
    );

    assign o_sram_addr  = u_sram_if.o_sram_addr;
    assign o_sram_wdata = u_sram_if.o_sram_wdata;
    assign o_sram_wstrb = u_sram_if.o_sram_wstrb;
    assign o_sram_we    = u_sram_if.o_sram_we;
    assign o_sram_oe    = u_sram_if.o_sram_oe;
    assign u_sram_if.i_sram_rdata = i_sram_rdata;

    logic [PARA_ADDR_WD-1:0] awfsm_addr;
    logic [PARA_ID_WD-1:0]   awfsm_id;
    logic                    awfsm_last;
    logic                    awfsm_err;
    logic                    awfsm_push;

    logic [PARA_ADDR_WD-1:0] arfsm_addr;
    logic [PARA_ID_WD-1:0]   arfsm_id;
    logic                    arfsm_last;
    logic                    arfsm_err;
    logic                    arfsm_push;

    logic [PARA_AX_ENTRY_WD-1:0] awfifo_in;
    logic [PARA_AX_ENTRY_WD-1:0] awfifo_out;
    logic awfifo_empty, awfifo_full, awfifo_pop;

    logic [PARA_W_ENTRY_WD-1:0] wfifo_in;
    logic [PARA_W_ENTRY_WD-1:0] wfifo_out;
    logic wfifo_empty, wfifo_full, wfifo_push, wfifo_pop;

    logic [PARA_AX_ENTRY_WD-1:0] arfifo_in;
    logic [PARA_AX_ENTRY_WD-1:0] arfifo_out;
    logic arfifo_empty, arfifo_full, arfifo_pop;

    logic [PARA_R_ENTRY_WD-1:0] rfifo_in;
    logic [PARA_R_ENTRY_WD-1:0] rfifo_out;
    logic rfifo_empty, rfifo_full, rfifo_push, rfifo_pop;

    logic [PARA_ID_WD+1:0] bfifo_in;
    logic [PARA_ID_WD+1:0] bfifo_out;
    logic bfifo_empty, bfifo_full, bfifo_push, bfifo_pop;

    logic req_write, req_read, grant_write, grant_read;
    logic u_awfsm_o_awready;
    logic u_arfsm_o_arready;

    assign u_axi_if.i_awaddr  = i_awaddr;
    assign u_axi_if.i_awvalid = i_awvalid;
    assign u_axi_if.i_awburst = aburst_t'(i_awburst);
    assign u_axi_if.i_awlen   = i_awlen;
    assign u_axi_if.i_awid    = i_awid;
    assign u_axi_if.i_awsize  = asize_t'(i_awsize);
    assign u_axi_if.i_wdata  = i_wdata;
    assign u_axi_if.i_wstrb  = i_wstrb;
    assign u_axi_if.i_wvalid = i_wvalid;
    assign u_axi_if.i_wlast  = i_wlast;
    assign o_awready         = u_axi_if.o_awready;
    assign o_wready          = u_axi_if.o_wready;

    assign u_axi_if.i_bready = i_bready;
    assign o_bid          = u_axi_if.o_bid;
    assign o_bresp        = u_axi_if.o_bresp;
    assign o_bvalid       = u_axi_if.o_bvalid;

    assign u_axi_if.i_araddr  = i_araddr;
    assign u_axi_if.i_arvalid = i_arvalid;
    assign u_axi_if.i_arburst = aburst_t'(i_arburst);
    assign u_axi_if.i_arlen   = i_arlen;
    assign u_axi_if.i_arid    = i_arid;
    assign u_axi_if.i_arsize  = asize_t'(i_arsize);
    assign o_arready         = u_axi_if.o_arready;
    assign u_axi_if.i_rready = i_rready;
    assign o_rid          = u_axi_if.o_rid;
    assign o_rdata        = u_axi_if.o_rdata;
    assign o_rresp        = u_axi_if.o_rresp;
    assign o_rvalid       = u_axi_if.o_rvalid;
    assign o_rlast        = u_axi_if.o_rlast;

    m_axfsm u_awfsm (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_axaddr(i_awaddr),
        .i_axvalid(i_awvalid),
        .o_axready(u_awfsm_o_awready),
        .i_axburst(aburst_t'(i_awburst)),
        .i_axlen(i_awlen),
        .i_axid(i_awid),
        .i_axsize(asize_t'(i_awsize)),
        .i_fifo_not_full(~awfifo_full),
        .o_axaddr_out(awfsm_addr),
        .o_push_fifo(awfsm_push),
        .o_id(awfsm_id),
        .o_last(awfsm_last),
        .o_err(awfsm_err)
    );

    m_axfsm u_arfsm (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_axaddr(i_araddr),
        .i_axvalid(i_arvalid),
        .o_axready(u_arfsm_o_arready),
        .i_axburst(aburst_t'(i_arburst)),
        .i_axlen(i_arlen),
        .i_axid(i_arid),
        .i_axsize(asize_t'(i_arsize)),
        .i_fifo_not_full(~arfifo_full),
        .o_axaddr_out(arfsm_addr),
        .o_push_fifo(arfsm_push),
        .o_id(arfsm_id),
        .o_last(arfsm_last),
        .o_err(arfsm_err)
    );

    assign u_axi_if.o_awready = u_awfsm_o_awready;
    assign u_axi_if.o_arready = u_arfsm_o_arready;

    m_fifo #(
        .PARA_FIFO_DATA_WD(PARA_AX_ENTRY_WD),
        .PARA_FIFO_DEPTH(PARA_FIFO_PTR_WD)
    ) u_awfifo (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_push(awfsm_push),
        .i_data(awfifo_in),
        .i_pop(awfifo_pop),
        .o_data(awfifo_out),
        .o_full(awfifo_full),
        .o_empty(awfifo_empty)
    );

    m_fifo #(
        .PARA_FIFO_DATA_WD(PARA_W_ENTRY_WD),
        .PARA_FIFO_DEPTH(PARA_FIFO_PTR_WD)
    ) u_wfifo (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_push(wfifo_push),
        .i_data(wfifo_in),
        .i_pop(wfifo_pop),
        .o_data(wfifo_out),
        .o_full(wfifo_full),
        .o_empty(wfifo_empty)
    );

    m_fifo #(
        .PARA_FIFO_DATA_WD(PARA_AX_ENTRY_WD),
        .PARA_FIFO_DEPTH(PARA_FIFO_PTR_WD)
    ) u_arfifo (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_push(arfsm_push),
        .i_data(arfifo_in),
        .i_pop(arfifo_pop),
        .o_data(arfifo_out),
        .o_full(arfifo_full),
        .o_empty(arfifo_empty)
    );

    m_fifo #(
        .PARA_FIFO_DATA_WD(PARA_R_ENTRY_WD),
        .PARA_FIFO_DEPTH(PARA_FIFO_PTR_WD)
    ) u_rfifo (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_push(rfifo_push),
        .i_data(rfifo_in),
        .i_pop(rfifo_pop),
        .o_data(rfifo_out),
        .o_full(rfifo_full),
        .o_empty(rfifo_empty)
    );

    m_fifo #(
        .PARA_FIFO_DATA_WD(PARA_ID_WD+2),
        .PARA_FIFO_DEPTH(PARA_FIFO_PTR_WD)
    ) u_bfifo (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_push(bfifo_push),
        .i_data(bfifo_in),
        .i_pop(bfifo_pop),
        .o_data(bfifo_out),
        .o_full(bfifo_full),
        .o_empty(bfifo_empty)
    );

    m_arbiter u_arbiter (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_req_write(req_write),
        .i_req_read(req_read),
        .o_grant_read(grant_read),
        .o_grant_write(grant_write)
    );

    m_sram_misc u_sram_misc (
        .i_grant_write(grant_write),
        .i_grant_read(grant_read),

        .i_axaddr_wr(awfsm_addr),
        .i_axid_wr(awfsm_id),
        .i_axlast_wr(awfsm_last),
        .i_axerr_wr(awfsm_err),
        .i_axwdata_wr(i_wdata),
        .i_axwstrb_wr(i_wstrb),
        .i_axaddr_rd(arfsm_addr),
        .i_axid_rd(arfsm_id),
        .i_axlast_rd(arfsm_last),
        .i_axerr_rd(arfsm_err),

        .i_awfifo_empty(awfifo_empty),
        .i_wfifo_empty(wfifo_empty),
        .i_wfifo_full(wfifo_full),
        .i_arfifo_empty(arfifo_empty),
        .i_rfifo_empty(rfifo_empty),
        .i_rfifo_full(rfifo_full),
        .i_bfifo_empty(bfifo_empty),
        .i_bfifo_full(bfifo_full),

        .i_awfifo_data_out(awfifo_out),
        .i_wfifo_data_out(wfifo_out),
        .i_arfifo_data_out(arfifo_out),
        .i_rfifo_data_out(rfifo_out),
        .i_bfifo_data_out(bfifo_out),

        .sram_if(u_sram_if),

        .o_awfifo_data_in(awfifo_in),
        .o_wfifo_data_in(wfifo_in),
        .o_arfifo_data_in(arfifo_in),
        .o_rfifo_data_in(rfifo_in),
        .o_bfifo_data_in(bfifo_in),

        .o_awfifo_pop(awfifo_pop),
        .o_wfifo_push(wfifo_push),
        .o_wfifo_pop(wfifo_pop),
        .o_arfifo_pop(arfifo_pop),
        .o_rfifo_push(rfifo_push),
        .o_rfifo_pop(rfifo_pop),
        .o_bfifo_push(bfifo_push),
        .o_bfifo_pop(bfifo_pop),

        .o_req_write(req_write),
        .o_req_read(req_read),
        .axi_if(u_axi_if.axi)
    );

endmodule: m_sram_ctl