`timescale 1ns/1ps

module tb_cordic_eml_serial_10in_mmio;
    localparam logic [31:0] BASE      = 32'h6001_0000;
    localparam logic [31:0] X_BASE    = BASE;
    localparam logic [31:0] Y_BASE    = BASE + 32'h40;
    localparam logic [31:0] START_REG = BASE + 32'h80;
    localparam logic [31:0] STATUS    = BASE + 32'h84;
    localparam logic [31:0] INVALID   = BASE + 32'h88;
    localparam logic [31:0] OUT_BASE  = BASE + 32'h100;

    logic clk = 1'b0;
    logic resetn = 1'b0;
    always #5 clk = ~clk;

    logic bus_valid = 1'b0;
    logic bus_write = 1'b0;
    logic [31:0] bus_addr = 32'd0;
    logic [31:0] bus_wdata = 32'd0;
    wire bus_ready;
    wire bus_resp_valid;
    logic bus_resp_ready = 1'b0;
    wire [31:0] bus_rdata;
    wire bus_error;
    wire busy;
    wire done_sticky;

    integer xv [0:9];
    integer yv [0:9];

    cordic_eml_serial_10in_mmio dut (
        .clk(clk), .resetn(resetn),
        .bus_valid(bus_valid), .bus_write(bus_write),
        .bus_addr(bus_addr), .bus_wdata(bus_wdata),
        .bus_ready(bus_ready),
        .bus_resp_valid(bus_resp_valid),
        .bus_resp_ready(bus_resp_ready),
        .bus_rdata(bus_rdata), .bus_error(bus_error),
        .busy(busy), .done_sticky(done_sticky)
    );

    task automatic access_reg(
        input logic wr,
        input logic [31:0] addr,
        input logic [31:0] data,
        output logic [31:0] result,
        output logic error
    );
        begin
            @(negedge clk);
            while (bus_ready !== 1'b1)
                @(negedge clk);
            bus_valid = 1'b1;
            bus_write = wr;
            bus_addr = addr;
            bus_wdata = data;

            @(posedge clk); #1;
            if (bus_resp_valid !== 1'b1)
                $fatal(1, "Missing MMIO response addr=%08h", addr);
            result = bus_rdata;
            error = bus_error;

            // Hold response for one cycle; data must remain stable.
            @(posedge clk); #1;
            if (bus_resp_valid !== 1'b1 ||
                bus_rdata !== result || bus_error !== error)
                $fatal(1, "MMIO response not held stable");

            @(negedge clk);
            bus_valid = 1'b0;
            bus_resp_ready = 1'b1;
            @(posedge clk); #1;
            if (bus_resp_valid !== 1'b0)
                $fatal(1, "MMIO response did not retire");
            bus_resp_ready = 1'b0;
        end
    endtask

    task automatic write_ok(input logic [31:0] addr,
                            input logic [31:0] data);
        logic [31:0] r;
        logic e;
        begin
            access_reg(1'b1, addr, data, r, e);
            if (e !== 1'b0)
                $fatal(1, "MMIO WRITE error addr=%08h", addr);
        end
    endtask

    task automatic read_ok(input logic [31:0] addr,
                           output logic [31:0] value);
        logic e;
        begin
            access_reg(1'b0, addr, 32'd0, value, e);
            if (e !== 1'b0)
                $fatal(1, "MMIO READ error addr=%08h", addr);
        end
    endtask

    task automatic load_pair(input integer ch,
                             input integer xq,
                             input integer yq);
        begin
            xv[ch] = xq;
            yv[ch] = yq;
            write_ok(X_BASE + 4*ch, xq);
            write_ok(Y_BASE + 4*ch, yq);
        end
    endtask

    task automatic run_case(input integer case_id,
                            input logic [9:0] expected_invalid);
        logic [31:0] status_word;
        logic [31:0] invalid_word;
        logic [31:0] output_word;
        integer polls;
        integer actual;
        integer expected;
        integer diff;
        real r;
        begin
            write_ok(START_REG, 32'd1);
            status_word = 32'd0;
            polls = 0;
            while (status_word[0] !== 1'b1 && polls < 200) begin
                read_ok(STATUS, status_word);
                polls = polls + 1;
            end
            if (status_word !== 32'h0000_0001)
                $fatal(1, "CASE %0d STATUS bad: %08h", case_id, status_word);

            // Sticky done and channel-invalid status
            repeat (3) @(posedge clk);
            read_ok(STATUS, status_word);
            if (status_word !== 32'h0000_0001)
                $fatal(1, "CASE %0d sticky DONE failed", case_id);
            read_ok(INVALID, invalid_word);
            if (invalid_word !== {22'd0, expected_invalid})
                $fatal(1, "CASE %0d INVALID=%08h expected=%03h",
                       case_id, invalid_word, expected_invalid);

            for (integer ch=0; ch<10; ch=ch+1) begin
                read_ok(OUT_BASE + 4*ch, output_word);
                actual = $signed(output_word);
                if (expected_invalid[ch]) begin
                    if (actual !== 0)
                        $fatal(1, "CASE %0d CH%0d invalid output not zero",case_id,ch);
                    $display("CASE %0d CH%0d invalid input flagged PASS",case_id,ch);
                end
                else begin
                    r = $exp($itor(xv[ch])/4096.0) - $ln($itor(yv[ch])/4096.0);
                    if (r >= 0.0)
                        expected = $rtoi(r*4096.0 + 0.5);
                    else
                        expected = $rtoi(r*4096.0 - 0.5);
                    diff = actual - expected;
                    $display("CASE %0d CH%0d EML_Q12=%0d expected=%0d diff=%0d",
                             case_id, ch, actual, expected, diff);
                    if (diff < -6 || diff > 6)
                        $fatal(1, "CASE %0d CH%0d EML mismatch", case_id, ch);
                end
            end
            $display("PASS: CASE %0d 10CH EML MMIO",case_id);
        end
    endtask

    logic [31:0] rdata;
    logic err;
    initial begin
        repeat (4) @(negedge clk);
        resetn = 1'b1;

        // Must not read results before first START.
        access_reg(1'b0, OUT_BASE, 32'd0, rdata, err);
        if (err !== 1'b1 || rdata !== 32'hDEAD_BEEF)
            $fatal(1, "Premature result read not rejected");
        $display("PASS: premature EML result READ rejected");

        // Case 1: all valid, same inputs as EML RTL verification
        load_pair(0,     0, 4096);
        load_pair(1,     0, 8192);
        load_pair(2,     0, 2048);
        load_pair(3,   914, 4096);
        load_pair(4,  -914, 4096);
        load_pair(5,  2839, 2048);
        load_pair(6, -2839, 8192);
        load_pair(7,  1661, 6144);
        load_pair(8, -1661, 3072);
        load_pair(9,   482, 4608);
        run_case(1, 10'h000);

        // Invalid addresses, read-only writes, sign/zero-extension.
        access_reg(1'b0, BASE+32'h28, 0, rdata, err);
        if (err !== 1'b1) $fatal(1, "Invalid address accepted");
        access_reg(1'b1, STATUS, 1, rdata, err);
        if (err !== 1'b1) $fatal(1, "STATUS write accepted");
        access_reg(1'b1, INVALID, 1, rdata, err);
        if (err !== 1'b1) $fatal(1, "INVALID write accepted");
        access_reg(1'b1, X_BASE, 32'h0000_FFFF, rdata, err);
        if (err !== 1'b1) $fatal(1, "Incorrect X sign-extension accepted");
        access_reg(1'b1, Y_BASE, 32'h0001_0000, rdata, err);
        if (err !== 1'b1) $fatal(1, "Incorrect Y zero-extension accepted");
        $display("PASS: invalid MMIO accesses/sign extension rejected");

        // Case 2: different valid inputs
        load_pair(0, -2500, 2560);
        load_pair(1, -2048, 3072);
        load_pair(2, -1178, 3584);
        load_pair(3,  -482, 4096);
        load_pair(4,     0, 4608);
        load_pair(5,   482, 5120);
        load_pair(6,   914, 5632);
        load_pair(7,  1178, 6144);
        load_pair(8,  1661, 6912);
        load_pair(9,  2500, 7680);
        run_case(2, 10'h000);

        // Case 3: invalid channels CH0 (X), CH1 (Y), CH9 (both)
        load_pair(0,  3000, 4096);
        load_pair(1,     0, 1024);
        load_pair(2,     0, 4096);
        load_pair(3,   914, 8192);
        load_pair(4,  -914, 2048);
        load_pair(5,  2839, 8192);
        load_pair(6, -2839, 2048);
        load_pair(7,  1661, 5632);
        load_pair(8, -1661, 3072);
        load_pair(9, -3000, 9000);
        run_case(3, 10'h203);

        $display("========================================");
        $display("ALL SERIAL 1-LANE EML MMIO TESTS PASSED");
        $display("========================================");
        $finish;
    end

    initial begin
        #20000;
        $fatal(1, "EML MMIO simulation timeout");
    end
endmodule
