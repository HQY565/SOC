`timescale 1ns/1ps

// EML(x,y) = exp(x) - ln(y), using existing verified 10CH CORDIC RTL.
// x: signed Q12, -2839..2839; y: unsigned Q12, 2048..8192.
// result: signed Q12. Results are meaningful only when done=1.
module cordic_eml_parallel_10ch (
    input  logic         clk,
    input  logic         resetn,
    input  logic         start,
    input  logic [159:0] x_q12_flat,
    input  logic [159:0] y_q12_flat,
    output logic [319:0] eml_q12_flat,
    output logic [9:0]   invalid_mask,
    output logic         busy,
    output logic         done
);
    wire [319:0] exp_result;
    wire [319:0] ln_result;
    wire [9:0]   exp_invalid;
    wire [9:0]   ln_invalid;
    wire exp_busy, ln_busy, exp_done, ln_done;

    cordic_exp_parallel_10ch u_exp (
        .clk(clk), .resetn(resetn), .start(start),
        .in_q12_flat(x_q12_flat),
        .exp_q12_flat(exp_result),
        .invalid_mask(exp_invalid),
        .busy(exp_busy), .done(exp_done)
    );

    cordic_ln_parallel_10ch u_ln (
        .clk(clk), .resetn(resetn), .start(start),
        .a_q12_flat(y_q12_flat),
        .ln_q12_flat(ln_result),
        .invalid_mask(ln_invalid),
        .busy(ln_busy), .done(ln_done)
    );

    assign busy = exp_busy | ln_busy;
    assign done = exp_done & ln_done;
    assign invalid_mask = exp_invalid | ln_invalid;

    generate
        for (genvar ch = 0; ch < 10; ch = ch + 1) begin : g_eml
            assign eml_q12_flat[ch*32 +: 32] =
                invalid_mask[ch] ? 32'd0 :
                ($signed(exp_result[ch*32 +: 32]) -
                 $signed(ln_result[ch*32 +: 32]));
        end
    endgenerate
endmodule
