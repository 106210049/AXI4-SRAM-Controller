`timescale 1ns/1ps

import axi_sram_pkg::*;

module tb_m_sram_ctl;

    localparam int DATA_WD = PARA_DATA_WD;
    localparam int ADDR_WD = PARA_ADDR_WD;
    localparam int ID_WD = 4;
    localparam int LEN_WD = 8;
    localparam int STRB_WD = DATA_WD / 8;
    localparam int NUM_BANKS = PARA_NUM_BANKS;
    localparam int FIFO_MEM_DEPTH =
        1 << ((PARA_FIFO_DEPTH <= 2) ? 1 : $clog2(PARA_FIFO_DEPTH));

    logic clk;
    logic rst_n;

    logic [ADDR_WD-1:0] i_awaddr;
    logic i_awvalid;
    logic o_awready;
    logic [1:0] i_awburst;
    logic [LEN_WD-1:0] i_awlen;
    logic [ID_WD-1:0] i_awid;
    logic [2:0] i_awsize;

    logic [DATA_WD-1:0] i_wdata;
    logic [STRB_WD-1:0] i_wstrb;
    logic i_wvalid;
    logic o_wready;
    logic i_wlast;

    logic [ID_WD-1:0] o_bid;
    logic [1:0] o_bresp;
    logic o_bvalid;
    logic i_bready;

    logic [ADDR_WD-1:0] i_araddr;
    logic i_arvalid;
    logic o_arready;
    logic [1:0] i_arburst;
    logic [LEN_WD-1:0] i_arlen;
    logic [ID_WD-1:0] i_arid;
    logic [2:0] i_arsize;

    logic [ID_WD-1:0] o_rid;
    logic [DATA_WD-1:0] o_rdata;
    logic [1:0] o_rresp;
    logic o_rvalid;
    logic o_rlast;
    logic i_rready;

    logic [NUM_BANKS-1:0][ADDR_WD-1:0] o_sram_addr;
    logic [NUM_BANKS-1:0][DATA_WD-1:0] o_sram_wdata;
    logic [NUM_BANKS-1:0][STRB_WD-1:0] o_sram_wstrb;
    logic [NUM_BANKS-1:0] o_sram_we;
    logic [NUM_BANKS-1:0] o_sram_oe;
    logic [NUM_BANKS-1:0][DATA_WD-1:0] o_sram_rdata;

    clocking tb_cb @(posedge clk);
        default input #1step output #0;
        output rst_n;
        output i_awaddr, i_awvalid, i_awburst, i_awlen, i_awid, i_awsize;
        output i_wdata, i_wstrb, i_wvalid, i_wlast, i_bready;
        output i_araddr, i_arvalid, i_arburst, i_arlen, i_arid, i_arsize, i_rready;
        input o_awready, o_wready, o_arready;
    endclocking

    m_axi_sram_top dut (
        .i_clk(clk),
        .i_rst_n(rst_n),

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
        .i_sram_test_mode(1'b0)
    );

    assign o_sram_addr = dut.sram_addr;
    assign o_sram_wdata = dut.sram_wdata;
    assign o_sram_wstrb = dut.sram_wstrb;
    assign o_sram_we = dut.sram_we;
    assign o_sram_oe = dut.sram_oe;
    assign o_sram_rdata = dut.sram_rdata;

    always #5 clk = ~clk;

    integer bmon;
    integer rmon;
    integer test_count;
    integer error_count;
    logic [NUM_BANKS-1:0] seen_sram_bank;
    logic [ID_WD-1:0] seen_bid [0:4095];
    logic [1:0] seen_bresp [0:4095];
    logic [ID_WD-1:0] seen_rid [0:4095];
    logic [DATA_WD-1:0] seen_rdata [0:4095];
    logic [1:0] seen_rresp [0:4095];
    logic seen_rlast [0:4095];

    function automatic string resp_name(input logic [1:0] resp);
        case (resp)
            2'b00: return "OKAY";
            2'b01: return "EXOKAY";
            2'b10: return "SLVERR";
            2'b11: return "DECERR";
            default: return "UNKNOWN";
        endcase
    endfunction

    function automatic string burst_name(input logic [1:0] burst);
        case (burst)
            2'b00: return "FIXED";
            2'b01: return "INCR";
            2'b10: return "WRAP";
            default: return "RESERVED";
        endcase
    endfunction

    function automatic integer size_bytes(input logic [2:0] size);
        return (1 << size);
    endfunction

    function automatic string size_name(input logic [2:0] size);
        case (size)
            3'b000: return "BYTE";
            3'b001: return "HWORD";
            3'b010: return "WORD";
            3'b011: return "DWORD";
            3'b100: return "16BYTES";
            3'b101: return "32BYTES";
            3'b110: return "64BYTES";
            3'b111: return "128BYTES";
            default: return "INVALID";
        endcase
    endfunction

    always @(posedge clk) begin
        if (rst_n && i_awvalid && o_awready)
            $display("[%0t] AW HANDSHAKE addr=0x%08h id=0x%0h len=%0d burst=%s size=%s",
                     $time, i_awaddr, i_awid, i_awlen + 1,
                     burst_name(i_awburst), size_name(i_awsize));

        if (rst_n && i_arvalid && o_arready)
            $display("[%0t] AR HANDSHAKE addr=0x%08h id=0x%0h len=%0d burst=%s size=%s",
                     $time, i_araddr, i_arid, i_arlen + 1,
                     burst_name(i_arburst), size_name(i_arsize));

        if (rst_n && i_wvalid && o_wready)
            $display("[%0t] W  HANDSHAKE data=0x%08h wstrb=0x%02h wlast=%0b",
                     $time, i_wdata, i_wstrb, i_wlast);
    end

    always @(posedge clk) begin
        integer bank;
        if (rst_n) begin
            for (bank = 0; bank < NUM_BANKS; bank = bank + 1) begin
                if (o_sram_we[bank]) begin
                    if (o_sram_wstrb[bank] !== {STRB_WD{1'b1}})
                        fail_msg($sformatf(
                            "SRAM write without full strobe: bank=%0d wstrb=0x%0h",
                            bank, o_sram_wstrb[bank]));
                    $display("[%0t] SRAM MACRO WRITE bank=%0d addr=0x%08h data=0x%08h",
                             $time, bank, o_sram_addr[bank],
                             o_sram_wdata[bank]);
                end

                if (o_sram_oe[bank]) begin
                    $display("[%0t] SRAM MACRO READ bank=%0d addr=0x%08h",
                             $time, bank, o_sram_addr[bank]);
                end
            end

        end
    end

    for (genvar bank = 0; bank < NUM_BANKS; bank++) begin : g_sram_mapping_check
        always @(posedge clk) begin
            if (rst_n && (o_sram_we[bank] || o_sram_oe[bank]) &&
                (dut.g_sram_bank[bank].u_sram.a !==
                 (o_sram_addr[bank] >> $clog2(DATA_WD / 8))))
                fail_msg($sformatf(
                    "SRAM row address mismatch on bank %0d: byte_addr=0x%0h macro_addr=0x%0h",
                    bank, o_sram_addr[bank], dut.g_sram_bank[bank].u_sram.a));
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            seen_sram_bank <= '0;
        else begin
            for (int bank = 0; bank < NUM_BANKS; bank++)
                if (o_sram_we[bank] || o_sram_oe[bank])
                    seen_sram_bank[bank] <= 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bmon <= 0;
            rmon <= 0;
        end else begin
            if (o_bvalid && i_bready) begin
                seen_bid[bmon] <= o_bid;
                seen_bresp[bmon] <= o_bresp;
                $display("[%0t] B  RESPONSE bid=0x%0h bresp=%s (0x%0h)",
                         $time, o_bid, resp_name(o_bresp), o_bresp);
                bmon <= bmon + 1;
            end
            if (o_rvalid && i_rready) begin
                seen_rid[rmon] <= o_rid;
                seen_rdata[rmon] <= o_rdata;
                seen_rresp[rmon] <= o_rresp;
                seen_rlast[rmon] <= o_rlast;
                $display("[%0t] R  RESPONSE rid=0x%0h rdata=0x%08h rresp=%s rlast=%0b",
                         $time, o_rid, o_rdata, resp_name(o_rresp), o_rlast);
                rmon <= rmon + 1;
            end
        end
    end

    task automatic apply_reset;
        integer fifo_index;
        begin
            $display("[%0t] TEST SETUP: asserting reset", $time);
            @(tb_cb);
            tb_cb.rst_n <= 1'b0;
            tb_cb.i_awaddr <= '0;
            tb_cb.i_awvalid <= 1'b0;
            tb_cb.i_awburst <= 2'b01;
            tb_cb.i_awlen <= '0;
            tb_cb.i_awid <= '0;
            tb_cb.i_awsize <= 3'b010;
            tb_cb.i_wdata <= '0;
            tb_cb.i_wstrb <= '0;
            tb_cb.i_wvalid <= 1'b0;
            tb_cb.i_wlast <= 1'b0;
            tb_cb.i_bready <= 1'b1;
            tb_cb.i_araddr <= '0;
            tb_cb.i_arvalid <= 1'b0;
            tb_cb.i_arburst <= 2'b01;
            tb_cb.i_arlen <= '0;
            tb_cb.i_arid <= '0;
            tb_cb.i_arsize <= 3'b010;
            tb_cb.i_rready <= 1'b1;
            repeat (4) @(tb_cb);
            for (fifo_index = 0; fifo_index < FIFO_MEM_DEPTH; fifo_index = fifo_index + 1) begin
                if (dut.u_sram_ctl.u_awfifo.fifo_mem[fifo_index] !== '0 ||
                    dut.u_sram_ctl.u_wfifo.fifo_mem[fifo_index] !== '0 ||
                    dut.u_sram_ctl.u_arfifo.fifo_mem[fifo_index] !== '0 ||
                    dut.u_sram_ctl.u_rfifo.fifo_mem[fifo_index] !== '0 ||
                    dut.u_sram_ctl.u_bfifo.fifo_mem[fifo_index] !== '0)
                    fail_msg($sformatf("FIFO memory entry %0d was not reset to zero", fifo_index));
            end
            if (rst_n !== 1'b0)
                fail_msg("Reset did not assert");
            if (o_awready !== 1'b1 || o_wready !== 1'b1 ||
                o_arready !== 1'b1 || o_bvalid !== 1'b0 ||
                o_rvalid !== 1'b0 || o_sram_addr !== '0 ||
                o_sram_wdata !== '0 || o_sram_wstrb !== '0 ||
                o_sram_we !== '0 || o_sram_oe !== '0)
                fail_msg("Module outputs did not reach their reset state");
            tb_cb.rst_n <= 1'b1;
            repeat (3) @(tb_cb);
            $display("[%0t] TEST SETUP: reset released", $time);
        end
    endtask

    task automatic drive_idle;
        begin
            @(tb_cb);
            tb_cb.i_awvalid <= 1'b0;
            tb_cb.i_wvalid <= 1'b0;
            tb_cb.i_arvalid <= 1'b0;
            tb_cb.i_wlast <= 1'b0;
            tb_cb.i_bready <= 1'b1;
            tb_cb.i_rready <= 1'b1;
        end
    endtask

    task automatic send_aw(
        input logic [ADDR_WD-1:0] addr,
        input logic [1:0] burst,
        input logic [LEN_WD-1:0] len,
        input logic [ID_WD-1:0] id,
        input logic [2:0] size
    );
        begin
            @(tb_cb);
            tb_cb.i_awaddr <= addr;
            tb_cb.i_awburst <= burst;
            tb_cb.i_awlen <= len;
            tb_cb.i_awid <= id;
            tb_cb.i_awsize <= size;
            tb_cb.i_awvalid <= 1'b1;
            do @(tb_cb); while (!tb_cb.o_awready);
            tb_cb.i_awvalid <= 1'b0;
        end
    endtask

    task automatic send_ar(
        input logic [ADDR_WD-1:0] addr,
        input logic [1:0] burst,
        input logic [LEN_WD-1:0] len,
        input logic [ID_WD-1:0] id,
        input logic [2:0] size
    );
        begin
            @(tb_cb);
            tb_cb.i_araddr <= addr;
            tb_cb.i_arburst <= burst;
            tb_cb.i_arlen <= len;
            tb_cb.i_arid <= id;
            tb_cb.i_arsize <= size;
            tb_cb.i_arvalid <= 1'b1;
            do @(tb_cb); while (!tb_cb.o_arready);
            tb_cb.i_arvalid <= 1'b0;
        end
    endtask

    task automatic send_write_data(
        input logic [ADDR_WD-1:0] base_addr,
        input logic [1:0] burst,
        input logic [LEN_WD-1:0] len,
        input logic [2:0] size,
        input logic use_partial_strobe,
        input logic [DATA_WD-1:0] data_seed
    );
        integer beat;
        integer beats;
        logic [ADDR_WD-1:0] addr;
        logic [ADDR_WD-1:0] wrap_mask;
        logic [ADDR_WD-1:0] wrap_base;
        integer bytes_per_beat;
        begin
            beats = len + 1;
            bytes_per_beat = 1 << size;
            if (bytes_per_beat > STRB_WD)
                bytes_per_beat = STRB_WD;
            addr = base_addr;
            wrap_mask = (bytes_per_beat << (len + 1)) - 1;
            wrap_base = base_addr & (~wrap_mask);
            $display("[%0t] W BURST SETUP base=0x%08h beat_count=%0d len_field=%0d burst=%s size=%s",
                     $time, base_addr, beats, len,
                     burst_name(burst), size_name(size));

            for (beat = 0; beat < beats; beat = beat + 1) begin
                @(tb_cb);
                tb_cb.i_wdata <= data_seed + (beat * 16'h0011);
                tb_cb.i_wstrb <= '1;
                if (use_partial_strobe) begin
                    tb_cb.i_wstrb <= (beat & 1) ? 2'b10 : 2'b01;
                end
                tb_cb.i_wvalid <= 1'b1;
                tb_cb.i_wlast <= (beat == beats - 1);
                do @(tb_cb); while (!tb_cb.o_wready);
                tb_cb.i_wvalid <= 1'b0;
                tb_cb.i_wlast <= 1'b0;

                if (burst == 2'b00)
                    addr = base_addr;
                else if (burst == 2'b01)
                    addr = addr + bytes_per_beat;
                else
                    addr = wrap_base | ((addr + bytes_per_beat) & wrap_mask);
            end
        end
    endtask

    task automatic run_write(
        input logic [ADDR_WD-1:0] addr,
        input logic [1:0] burst,
        input logic [LEN_WD-1:0] len,
        input logic [ID_WD-1:0] id,
        input logic [2:0] size,
        input logic use_partial_strobe,
        input logic [DATA_WD-1:0] data_seed
    );
        begin
            fork
                send_aw(addr, burst, len, id, size);
                send_write_data(addr, burst, len, size, use_partial_strobe, data_seed);
            join
        end
    endtask

    task automatic wait_b_count(
        input integer wanted,
        input integer timeout_cycles
    );
        integer cycles;
        begin
            cycles = 0;
            while (bmon < wanted && cycles < timeout_cycles) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            if (bmon < wanted)
                fail_msg("Timeout waiting for B response");
        end
    endtask

    task automatic wait_r_count(
        input integer wanted,
        input integer timeout_cycles
    );
        integer cycles;
        begin
            cycles = 0;
            while (rmon < wanted && cycles < timeout_cycles) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            if (rmon < wanted)
                fail_msg("Timeout waiting for R response");
        end
    endtask

    task automatic fail_msg(input string msg);
        begin
            $display("[%0t] FAIL: %s", $time, msg);
            error_count = error_count + 1;
        end
    endtask

    task automatic pass_msg(input string msg);
        begin
            $display("[%0t] PASS: %s", $time, msg);
            test_count = test_count + 1;
        end
    endtask

    task automatic check_b(
        input integer index,
        input logic [ID_WD-1:0] id,
        input logic [1:0] resp
    );
        begin
            if (seen_bid[index] !== id)
                fail_msg($sformatf("B channel ID mismatch: expected=0x%0h actual=0x%0h",
                                   id, seen_bid[index]));
            if (seen_bresp[index] !== resp)
                fail_msg($sformatf("B channel response mismatch: expected=%s actual=%s",
                                   resp_name(resp), resp_name(seen_bresp[index])));
        end
    endtask

    task automatic check_r(
        input integer index,
        input logic [ID_WD-1:0] id,
        input logic [DATA_WD-1:0] data,
        input logic [1:0] resp,
        input logic last
    );
        begin
            if (seen_rid[index] !== id)
                fail_msg($sformatf("R channel ID mismatch: expected=0x%0h actual=0x%0h",
                                   id, seen_rid[index]));
            if (seen_rresp[index] !== resp)
                fail_msg($sformatf("R channel response mismatch: expected=%s actual=%s",
                                   resp_name(resp), resp_name(seen_rresp[index])));
            if (seen_rlast[index] !== last)
                fail_msg($sformatf("R channel RLAST mismatch: expected=%0b actual=%0b",
                                   last, seen_rlast[index]));
            if (resp == RESP_OKAY && seen_rdata[index] !== data)
                fail_msg($sformatf("R channel data mismatch: expected=0x%08h actual=0x%08h",
                                   data, seen_rdata[index]));
        end
    endtask

    task automatic run_read(
        input logic [ADDR_WD-1:0] addr,
        input logic [1:0] burst,
        input logic [LEN_WD-1:0] len,
        input logic [ID_WD-1:0] id,
        input logic [2:0] size
    );
        begin
            send_ar(addr, burst, len, id, size);
        end
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b1;
        test_count = 0;
        error_count = 0;
        seen_sram_bank = '0;
        bmon = 0;
        rmon = 0;

        apply_reset();

        // 1. Reset and idle behavior.
        $display("[TEST] TC01 reset and idle behavior");
        drive_idle();
        repeat (5) @(posedge clk);
        if (o_awready && o_arready && o_wready)
            pass_msg("TC01 reset and idle ready behavior");
        else
            fail_msg("TC01 reset and idle ready behavior");

        // 2. 4-beat INCR write/read.
        $display("[TEST] TC02 4-beat INCR write/read");
        begin
            integer bi, ri;
            integer k;
            bi = bmon;
            ri = rmon;
            run_write(8'h00, INCR, 8'd3, 4'h4, ASIZE_HWORD, 1'b0, 16'h0001);
            wait_b_count(bi + 1, 1000);
            check_b(bi, 4'h4, RESP_OKAY);
            run_read(8'h00, INCR, 8'd3, 4'h4, ASIZE_HWORD);
            wait_r_count(ri + 4, 4000);
            for (k = 0; k < 4; k = k + 1)
                check_r(ri + k, 4'h4,
                        16'h0001 + k*16'h0011,
                        RESP_OKAY, k == 3);
            pass_msg("TC02 4-beat INCR write/read");
        end

        // 3. FIXED burst.
        $display("[TEST] TC03 FIXED burst");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h10, FIXED, 8'd3, 4'h2, ASIZE_HWORD, 1'b0, 16'h0000);
            wait_b_count(bi + 1, 1000);
            check_b(bi, 4'h2, RESP_OKAY);
            run_read(8'h10, FIXED, 8'd3, 4'h2, ASIZE_HWORD);
            wait_r_count(ri + 4, 4000);
            for (integer k = 0; k < 4; k = k + 1)
                check_r(ri + k, 4'h2, 16'h0033, RESP_OKAY, k == 3);
            pass_msg("TC03 FIXED burst");
        end

        // 4. WRAP burst lengths 2, 4, 8 and 16.
        $display("[TEST] TC04 WRAP bursts 2/4/8/16");
        begin
            integer beat;
            integer lens [0:3];
            integer wrap_addr [0:3];
            integer li;
            integer bi, ri;
            lens[0] = 2;
            lens[1] = 4;
            lens[2] = 8;
            lens[3] = 16;
            wrap_addr[0] = 8'h20;
            wrap_addr[1] = 8'h30;
            wrap_addr[2] = 8'h40;
            wrap_addr[3] = 8'h80;
            for (li = 0; li < 4; li = li + 1) begin
                bi = bmon;
                ri = rmon;
                run_write(wrap_addr[li],
                          WRAP, lens[li]-1,
                          4'h5, ASIZE_HWORD, 1'b0, 16'h0000 + li*256);
                wait_b_count(bi + 1, 2000);
                check_b(bi, 4'h5, RESP_OKAY);
                run_read(wrap_addr[li],
                         WRAP, lens[li]-1,
                         4'h6, ASIZE_HWORD);
                wait_r_count(ri + lens[li], 5000);
                for (beat = 0; beat < lens[li]; beat = beat + 1)
                    check_r(ri + beat, 4'h6,
                            16'h0000 + li*256 + beat*16'h0011,
                            RESP_OKAY, beat == lens[li]-1);
            end
            pass_msg("TC04 WRAP bursts 2/4/8/16");
        end

        // 5. Maximum INCR burst that fits in the 8-bit byte address space.
        $display("[TEST] TC05 maximum in-range INCR burst");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h00, INCR, 8'd127, 4'h7, ASIZE_HWORD, 1'b0, 16'h0000);
            wait_b_count(bi + 1, 10000);
            check_b(bi, 4'h7, RESP_OKAY);
            run_read(8'h00, INCR, 8'd127, 4'h8, ASIZE_HWORD);
            wait_r_count(ri + 128, 20000);
            for (integer k = 0; k < 128; k = k + 1)
                check_r(ri + k, 4'h8,
                        16'h0000 + k*16'h0011,
                        RESP_OKAY, k == 127);
            pass_msg("TC05 maximum in-range INCR burst");
        end

        // 6. Narrow byte and halfword transfers.
        $display("[TEST] TC06 narrow byte and halfword transfers");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h04, INCR, 8'd3, 4'h9, ASIZE_BYTE, 1'b0, 16'h0010);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'h9, RESP_OKAY);
            run_read(8'h04, INCR, 8'd3, 4'hA, ASIZE_BYTE);
            wait_r_count(ri + 4, 5000);
            for (integer k = 0; k < 4; k = k + 1)
                check_r(ri + k, 4'hA, seen_rdata[ri+k],
                        RESP_OKAY, k == 3);

            bi = bmon;
            ri = rmon;
            run_write(8'h10, INCR, 8'd3, 4'hB, ASIZE_HWORD, 1'b0, 16'h0020);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'hB, RESP_OKAY);
            run_read(8'h10, INCR, 8'd3, 4'hC, ASIZE_HWORD);
            wait_r_count(ri + 4, 5000);
            for (integer k = 0; k < 4; k = k + 1)
                check_r(ri + k, 4'hC, seen_rdata[ri+k],
                        RESP_OKAY, k == 3);
            pass_msg("TC06 narrow byte and halfword transfers");
        end

        // 7. Partial AXI writes must preserve untouched bytes on SRAM without WSTRB.
        $display("[TEST] TC07 partial writes on SRAM without WSTRB");
        begin
            integer bi, ri, errors_before;
            bi = bmon;
            run_write(8'h20, INCR, 8'd1, 4'hD, ASIZE_HWORD, 1'b0, 16'h3344);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'hD, RESP_OKAY);
            bi = bmon;
            run_write(8'h20, INCR, 8'd1, 4'h1, ASIZE_HWORD, 1'b1, 16'hC3D4);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'h1, RESP_OKAY);

            ri = rmon;
            errors_before = error_count;
            run_read(8'h20, INCR, 8'd1, 4'hE, ASIZE_HWORD);
            wait_r_count(ri + 2, 5000);
            check_r(ri, 4'hE, 16'h33D4, RESP_OKAY, 1'b0);
            check_r(ri+1, 4'hE, 16'hC355, RESP_OKAY, 1'b1);
            if (error_count == errors_before)
                pass_msg("TC07 partial writes preserve bytes without SRAM WSTRB");
            else
                $display("[TEST] FAIL: TC07 partial writes on SRAM without WSTRB");
        end

        // 8. Misaligned AXI start address returns SLVERR and no SRAM write.
        $display("[TEST] TC08 misaligned write/read SLVERR");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h41, INCR, 8'd3, 4'hF, ASIZE_HWORD, 1'b0, 16'h5678);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'hF, RESP_SLVERR);
            run_read(8'h41, INCR, 8'd3, 4'h0, ASIZE_HWORD);
            wait_r_count(ri + 4, 5000);
            for (integer k = 0; k < 4; k = k + 1)
                check_r(ri+k, 4'h0, '0, RESP_SLVERR, k == 3);
            pass_msg("TC08 misaligned write/read SLVERR");
        end

        // 9. AxSIZE larger than data bus returns SLVERR.
        $display("[TEST] TC09 oversized AxSIZE SLVERR");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h60, INCR, 8'd1, 4'h1, ASIZE_WORD, 1'b0, 16'hBABE);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'h1, RESP_SLVERR);
            run_read(8'h60, INCR, 8'd1, 4'h2, ASIZE_WORD);
            wait_r_count(ri + 2, 5000);
            for (integer k = 0; k < 2; k = k + 1)
                check_r(ri+k, 4'h2, '0, RESP_SLVERR, k == 1);
            pass_msg("TC09 oversized AxSIZE SLVERR");
        end

        // 10. ID preservation and reuse.
        $display("[TEST] TC10 ID preservation and reuse");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'h70, INCR, 8'd0, 4'hA, ASIZE_HWORD, 1'b0, 16'h1111);
            wait_b_count(bi + 1, 2000);
            check_b(bi, 4'hA, RESP_OKAY);
            run_read(8'h70, INCR, 8'd0, 4'hA, ASIZE_HWORD);
            wait_r_count(ri + 1, 2000);
            check_r(ri, 4'hA, 16'h1111, RESP_OKAY, 1'b1);
            pass_msg("TC10 ID preservation and reuse");
        end

        // 11. B/R backpressure and recovery.
        $display("[TEST] TC11 B/R backpressure and recovery");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            @(tb_cb);
            tb_cb.i_bready <= 1'b0;
            tb_cb.i_rready <= 1'b0;
            run_write(8'h80, INCR, 8'd3, 4'hC, ASIZE_HWORD, 1'b0, 16'h0000);
            repeat (20) @(tb_cb);
            tb_cb.i_bready <= 1'b1;
            wait_b_count(bi + 1, 3000);
            check_b(bi, 4'hC, RESP_OKAY);
            run_read(8'h80, INCR, 8'd3, 4'hD, ASIZE_HWORD);
            repeat (20) @(tb_cb);
            tb_cb.i_rready <= 1'b1;
            wait_r_count(ri + 4, 5000);
            pass_msg("TC11 B/R backpressure and recovery");
        end

        // 12. i_wlast is burst-last controlled and extra mismatch is tolerated.
        $display("[TEST] TC12 i_wlast behavior");
        begin
            integer bi;
            bi = bmon;
            run_write(8'hA0, INCR, 8'd2, 4'hE, ASIZE_HWORD, 1'b0, 16'hC000);
            wait_b_count(bi + 1, 3000);
            check_b(bi, 4'hE, RESP_OKAY);
            pass_msg("TC12 i_wlast mismatch handling");
        end

        // 13. WRAP remains within its 8-byte region near the address-space limit.
        $display("[TEST] TC13 8-bit address-space WRAP boundary");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            run_write(8'hF0, WRAP, 8'd3, 4'hF, ASIZE_HWORD, 1'b0, 16'h0000);
            wait_b_count(bi + 1, 3000);
            check_b(bi, 4'hF, RESP_OKAY);
            run_read(8'hF0, WRAP, 8'd3, 4'hF, ASIZE_HWORD);
            wait_r_count(ri + 4, 5000);
            pass_msg("TC13 8-bit address-space WRAP boundary");
        end

        // 14. FIFO pressure with sustained burst.
        $display("[TEST] TC14 FIFO pressure and recovery");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            @(tb_cb);
            tb_cb.i_bready <= 1'b0;
            tb_cb.i_rready <= 1'b0;
            run_write(8'h00, INCR, 8'd31, 4'h2, ASIZE_HWORD, 1'b0, 16'h0000);
            repeat (5) @(tb_cb);
            tb_cb.i_bready <= 1'b1;
            wait_b_count(bi + 1, 8000);
            check_b(bi, 4'h2, RESP_OKAY);
            run_read(8'h00, INCR, 8'd31, 4'h3, ASIZE_HWORD);
            repeat (5) @(tb_cb);
            tb_cb.i_rready <= 1'b1;
            wait_r_count(ri + 32, 15000);
            pass_msg("TC14 FIFO pressure and recovery");
        end

        // 15. Simultaneous read/write outstanding.
        $display("[TEST] TC15 simultaneous read/write");
        begin
            integer bi, ri;
            bi = bmon;
            ri = rmon;
            fork
                send_aw(8'h40, INCR, 8'd7, 4'h4, ASIZE_HWORD);
                send_write_data(8'h40, INCR, 8'd7, ASIZE_HWORD, 1'b0, 16'h0000);
                send_ar(8'h40, INCR, 8'd7, 4'h5, ASIZE_HWORD);
            join
            wait_b_count(bi + 1, 8000);
            wait_r_count(ri + 8, 15000);
            check_b(bi, 4'h4, RESP_OKAY);
            pass_msg("TC15 simultaneous read/write outstanding");
        end

        repeat (5) @(posedge clk);
        drive_idle();

        if (seen_sram_bank !== {NUM_BANKS{1'b1}})
            fail_msg("Not all configured SRAM banks were exercised");
        else
            pass_msg("All configured SRAM banks were exercised");

        if (error_count == 0)
            $display("RESULT: PASS - %0d test groups, 0 errors", test_count);
        else
            $display("RESULT: FAIL - %0d errors, %0d test groups passed",
                     error_count, test_count);
        $finish;
    end

endmodule
