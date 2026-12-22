import axi_sram_pkg::*;

interface axi_if (input logic i_clk, input logic i_rst_n);

    // ============================================================================
    // AXI Write Address Channel (AW)
    // ============================================================================
    logic [PARA_ADDR_WD-1:0]       i_awaddr    ;
    logic                          i_awvalid   ;
    logic                          o_awready   ;
    aburst_t                       i_awburst   ;
    logic [PARA_LEN_WD-1:0]        i_awlen     ;
    logic [PARA_ID_WD-1:0]         i_awid      ;
    asize_t                        i_awsize    ;

    // ============================================================================
    // AXI Write Data Channel (W)
    // ============================================================================
    logic [PARA_DATA_WD-1:0]       i_wdata     ;
    logic [PARA_STRB_WD-1:0]       i_wstrb     ;
    logic                          i_wvalid    ;
    logic                          o_wready    ;
    logic                          i_wlast     ;

    // ============================================================================
    // AXI Write Response Channel (B)
    // ============================================================================
    logic [PARA_ID_WD-1:0]         o_bid       ;
    aresp_t                        o_bresp     ;
    logic                          o_bvalid    ;
    logic                          i_bready    ;

    // ============================================================================
    // AXI Read Address Channel (AR)
    // ============================================================================
    logic [PARA_ADDR_WD-1:0]       i_araddr    ;
    logic                          i_arvalid   ;
    logic                          o_arready   ;
    aburst_t                       i_arburst   ;               
    logic [PARA_LEN_WD-1:0]        i_arlen     ;
    logic [PARA_ID_WD-1:0]         i_arid      ;
    asize_t                        i_arsize    ;
    
    // ============================================================================
    // AXI Read Data Channel (R)
    // ============================================================================
    logic [PARA_ID_WD-1:0]         o_rid       ;
    logic [PARA_DATA_WD-1:0]       o_rdata     ;
    aresp_t                        o_rresp     ;
    logic                          o_rvalid    ;
    logic                          o_rlast     ;
    logic                          i_rready    ;

    modport axi (
        input                          i_clk       ,
        input                          i_rst_n     ,
        // ============================================================================
        // AXI Write Address Channel (AW)
        // ============================================================================
        input                          i_awaddr    ,
        input                          i_awvalid   ,
        output                         o_awready   ,
        input                          i_awburst   ,
        input                          i_awlen     ,
        input                          i_awid      ,
        input                          i_awsize    ,

        // ============================================================================
        // AXI Write Data Channel (W)
        // ============================================================================
        input                          i_wdata     ,
        input                          i_wstrb     ,
        input                          i_wvalid    ,
        output                         o_wready    ,
        input                          i_wlast     ,

        // ============================================================================
        // AXI Write Response Channel (B)
        // ============================================================================
        output                         o_bid       ,
        output                         o_bresp     ,
        output                         o_bvalid    ,
        input                          i_bready    ,

        // ============================================================================
        // AXI Read Address Channel (AR)
        // ============================================================================
        input                          i_araddr    ,
        input                          i_arvalid   ,
        output                         o_arready   ,
        input                          i_arburst   ,               
        input                          i_arlen     ,
        input                          i_arid      ,
        input                          i_arsize    ,
        
        // ============================================================================
        // AXI Read Data Channel (R)
        // ============================================================================
        output                         o_rid       ,
        output                         o_rdata     ,
        output                         o_rresp     ,
        output                         o_rvalid    ,
        output                         o_rlast     ,
        input                          i_rready    
    );
endinterface: axi_if