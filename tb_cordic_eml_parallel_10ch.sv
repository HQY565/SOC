`timescale 1ns/1ps

module tb_cordic_eml_parallel_10ch;
    logic clk = 1'b0;
    logic resetn = 1'b0;
    logic start = 1'b0;
    logic [159:0] x_q12_flat = '0;
    logic [159:0] y_q12_flat = '0;
    wire [319:0] eml_q12_flat;
    wire [9:0] invalid_mask;
    wire busy, done;
    integer xv [0:9];
    integer yv [0:9];

    always #5 clk = ~clk;

    cordic_eml_parallel_10ch dut (
        .clk(clk), .resetn(resetn), .start(start),
        .x_q12_flat(x_q12_flat),
        .y_q12_flat(y_q12_flat),
        .eml_q12_flat(eml_q12_flat),
        .invalid_mask(invalid_mask),
        .busy(busy), .done(done)
    );

    task automatic set_pair(input integer ch,
                             input integer xq, input integer yq);
        begin
            xv[ch] = xq;
            yv[ch] = yq;
            x_q12_flat[ch*16 +: 16] = xq[15:0];
            y_q12_flat[ch*16 +: 16] = yq[15:0];
        end
    endtask

    task automatic run_case(input integer case_id,
                            input logic [9:0] expected_invalid);
        integer cycles, actual, expected;
        real ref_real;
        begin
            @(negedge clk);
            start = 1'b1;
            @(posedge clk);
            #1;
            if (busy !== 1'b1 || done !== 1'b0)
                $fatal(1, "CASE %0d START failed", case_id);
            @(negedge clk);
            start = 1'b0;

            cycles = 0;
            while (done !== 1'b1 && cycles < 25) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
            if (done !== 1'b1 || busy !== 1'b0 || cycles != 16)
                $fatal(1, "CASE %0d iteration/DONE failure: %0d",
                       case_id, cycles);
            if (invalid_mask !== expected_invalid)
                $fatal(1, "CASE %0d invalid mask=%03h expected=%03h",
                       case_id, invalid_mask, expected_invalid);

            for (integer ch = 0; ch < 10; ch = ch + 1) begin
                actual = $signed(eml_q12_flat[ch*32 +: 32]);
                if (expected_invalid[ch]) begin
                    if (actual !== 0)
                        $fatal(1, "CASE %0d CH%0d invalid output not zero",
                               case_id, ch);
                    $display("CASE %0d CH%0d correctly flagged invalid",
                             case_id, ch);
                end else begin
                    ref_real = $exp($itor(xv[ch]) / 4096.0) -
                               $ln($itor(yv[ch]) / 4096.0);
                    if (ref_real >= 0.0)
                        expected = $rtoi(ref_real * 4096.0 + 0.5);
                    else
                        expected = $rtoi(ref_real * 4096.0 - 0.5);
                    $display("CASE %0d CH%0d xQ12=%0d yQ12=%0d EML_Q12=%0d ref=%0d diff=%0d",
                             case_id, ch, xv[ch], yv[ch], actual,
                             expected, actual-expected);
                    if (actual < expected-6 || actual > expected+6)
                        $fatal(1, "CASE %0d CH%0d EML mismatch", case_id, ch);
                end
            end

            repeat (3) @(posedge clk);
            #1;
            if (done !== 1'b1)
                $fatal(1, "CASE %0d sticky DONE failed", case_id);
            $display("PASS: CASE %0d 10CH EML complete in %0d clocks",
                     case_id, cycles);
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        resetn = 1'b1;

        // CASE 1: All valid. EML(0,1) = 1, EML(0,2) = 1-ln(2).
        set_pair(0,     0, 4096);
        set_pair(1,     0, 8192);
        set_pair(2,     0, 2048);
        set_pair(3,   914, 4096);
        set_pair(4,  -914, 4096);
        set_pair(5,  2839, 2048);
        set_pair(6, -2839, 8192);
        set_pair(7,  1661, 6144);
        set_pair(8, -1661, 3072);
        set_pair(9,   482, 4608);
        run_case(1, 10'h000);

        // CASE 2: Another ten valid input pairs.
        set_pair(0, -2500, 2560);
        set_pair(1, -2048, 3072);
        set_pair(2, -1178, 3584);
        set_pair(3,  -482, 4096);
        set_pair(4,     0, 4608);
        set_pair(5,   482, 5120);
        set_pair(6,   914, 5632);
        set_pair(7,  1178, 6144);
        set_pair(8,  1661, 6912);
        set_pair(9,  2500, 7680);
        run_case(2, 10'h000);

        // CASE 3: CH0 exp invalid; CH1 ln invalid; CH9 both invalid.
        set_pair(0,  3000, 4096);
        set_pair(1,     0, 1024);
        set_pair(2,     0, 4096);
        set_pair(3,   914, 8192);
        set_pair(4,  -914, 2048);
        set_pair(5,  2839, 8192);
        set_pair(6, -2839, 2048);
        set_pair(7,  1661, 5632);
        set_pair(8, -1661, 3072);
        set_pair(9, -3000, 9000);
        run_case(3, 10'h203);

        $display("=========================================");
        $display("ALL 10-CHANNEL EML RTL TESTS PASSED");
        $display("=========================================");
        $finish;
    end

    initial begin
        #5000;
        $fatal(1, "EML simulation timeout");
    end
endmodule
