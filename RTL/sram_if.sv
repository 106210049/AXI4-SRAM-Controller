import axi_sram_pkg::*;

interface sram_if (input logic i_clk, input logic i_rst_n);

    logic [PARA_NUM_BANKS-1:0][PARA_ADDR_WD-1:0]    o_sram_addr     ;
    logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0]    o_sram_wdata    ;
    logic [PARA_NUM_BANKS-1:0][PARA_STRB_WD-1:0]    o_sram_wstrb    ;
    logic [PARA_NUM_BANKS-1:0]                      o_sram_we       ;
    logic [PARA_NUM_BANKS-1:0]                      o_sram_oe       ;
    logic [PARA_NUM_BANKS-1:0][PARA_DATA_WD-1:0]    i_sram_rdata    ;

    modport sram (
        input       i_clk            ,
        input       i_rst_n         ,
        output      o_sram_addr     ,
        output      o_sram_wdata    ,
        output      o_sram_wstrb    ,
        output      o_sram_we       ,
        output      o_sram_oe       ,
        input       i_sram_rdata    
    );
endinterface: sram_if