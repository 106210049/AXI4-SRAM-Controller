`timescale 1ns/1ps

module m_sram_256x16 #(
    parameter int ADDR_WD = 8,
    parameter int DATA_WD = 16,
    parameter int WORDS   = 256
) (
    input  logic [ADDR_WD-1:0] a,
    input  logic [DATA_WD-1:0] din,
    output wire  [DATA_WD-1:0] dout,
    input  logic               clk,
    input  logic               oe,
    input  logic               wr,
    input  logic               test_mode
);
    wire [DATA_WD-1:0] ramout;

`ifdef SYNTHESIS
    CDK_S256x16 RAM_256x16_INST (
        .ADDRESS   (a),
        .DATA_IN   (din),
        .DATA_OUT  (ramout),
        .CLOCK     (clk),
        .WR_ENABLE (wr),
        .ENABLE    (oe)
    );
`else
    logic [DATA_WD-1:0] mem [0:WORDS-1];
    logic [DATA_WD-1:0] rdata = '0;

    initial begin
        for (int i = 0; i < WORDS; i++)
            mem[i] = '0;
    end

    always @(posedge clk) begin
        if (wr)
            mem[a] <= din;
        else if (oe)
            rdata <= mem[a];
    end

    assign ramout = rdata;
`endif

`ifdef SYNTHESIS
    assign dout = test_mode ? din : ramout;
`else
    assign #2 dout = test_mode ? din : ramout;
`endif

endmodule
