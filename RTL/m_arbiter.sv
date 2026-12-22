module m_arbiter (
    // ============================================================================
    // Global Signals
    // ============================================================================
    input logic                        i_clk            ,
    input logic                        i_rst_n          ,
    // ============================================================================
    // Write Request Condition
    // ============================================================================
    input logic                        i_req_write      ,
    // ============================================================================
    // Read Request Condition
    // ============================================================================
    input logic                        i_req_read       ,
    // ============================================================================
    // Arbiter Outputs
    // ============================================================================
    output logic                        o_grant_read    ,
    output logic                        o_grant_write
);

    logic arb_toggle;
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            arb_toggle <= 1'b0;
        end else if (i_req_write | i_req_read) begin
            arb_toggle <= ~arb_toggle;
        end
    end

    assign o_grant_read = i_req_read & (~i_req_write | arb_toggle);
    assign o_grant_write = i_req_write & ~(i_req_read & arb_toggle);

endmodule: m_arbiter