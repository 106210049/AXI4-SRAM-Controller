import axi_sram_pkg::*;

module m_axi_sram_top (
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

    output logic [PARA_ID_WD-1:0]   o_bid,
    output logic [1:0]              o_bresp,
    output logic                    o_bvalid,
    input  logic                    i_bready,

    input  logic [PARA_ADDR_WD-1:0] i_araddr,
    input  logic                    i_arvalid,
    output logic                    o_arready,
    input  logic [1:0]              i_arburst,
    input  logic [PARA_LEN_WD-1:0]  i_arlen,
    input  logic [PARA_ID_WD-1:0]   i_arid,
    input  logic [2:0]              i_arsize,

    output logic [PARA_ID_WD-1:0]   o_rid,
    output logic [PARA_DATA_WD-1:0] o_rdata,
    output logic [1:0]              o_rresp,
    output logic                    o_rvalid,
    output logic                    o_rlast,
    input  logic                    i_rready,

    input logic i_sram_test_mode
);
    logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0] sram_addr;
    logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] sram_wdata;
    logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0] sram_wstrb;
    logic [PARA_NUM_BANKS-1:0] sram_we;
    logic [PARA_NUM_BANKS-1:0] sram_oe;
    logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0] sram_rdata;

    m_sram_ctl u_sram_ctl (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_awaddr(i_awaddr),
        .i_awvalid(i_awvalid),
        .o_awready(o_awready),
        .i_awburst(i_awburst),
        .i_awlen(i_awlen),
        .i_awid(i_awid),
        .i_awsize(i_awsize),
        .i_wdata(i_wdata),
        .i_wstrb(i_wstrb),
        .i_wvalid(i_wvalid),
        .o_wready(o_wready),
        .i_wlast(i_wlast),
        .o_bid(o_bid),
        .o_bresp(o_bresp),
        .o_bvalid(o_bvalid),
        .i_bready(i_bready),
        .i_araddr(i_araddr),
        .i_arvalid(i_arvalid),
        .o_arready(o_arready),
        .i_arburst(i_arburst),
        .i_arlen(i_arlen),
        .i_arid(i_arid),
        .i_arsize(i_arsize),
        .o_rid(o_rid),
        .o_rdata(o_rdata),
        .o_rresp(o_rresp),
        .o_rvalid(o_rvalid),
        .o_rlast(o_rlast),
        .i_rready(i_rready),
        .o_sram_addr(sram_addr),
        .o_sram_wdata(sram_wdata),
        .o_sram_wstrb(sram_wstrb),
        .o_sram_we(sram_we),
        .o_sram_oe(sram_oe),
        .i_sram_rdata(sram_rdata)
    );

    for (genvar bank = 0; bank < PARA_NUM_BANKS; bank++) begin : g_sram_bank
        wire [PARA_ADDR_WD-1:0] bank_addr;
        wire [7:0] bank_word_addr;
        wire [PARA_DATA_WD-1:0] bank_wdata;

        assign bank_addr = sram_addr[bank];
        assign bank_word_addr = bank_addr >> $clog2(PARA_DATA_WD / 8);
        assign bank_wdata = sram_wdata[bank];

        m_sram_256x16 #(
            .ADDR_WD(8),
            .DATA_WD(PARA_DATA_WD),
            .WORDS(256)
        ) u_sram (
            .a(bank_word_addr),
            .din(bank_wdata),
            .dout(sram_rdata[bank]),
            .clk(i_clk),
            .oe(sram_oe[bank]),
            .wr(sram_we[bank]),
            .test_mode(i_sram_test_mode)
        );
    end
endmodule
