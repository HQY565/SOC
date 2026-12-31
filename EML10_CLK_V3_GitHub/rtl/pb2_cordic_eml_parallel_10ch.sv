
`timescale 1ns/1ps

module pb2_cordic_eml_parallel_10ch (
    input  logic         clk,
    input  logic         resetn,
    input  logic         start,

    // 10 signed Q12 inputs for exp(x)
    input  logic [159:0] x_q12_flat,

    // 10 unsigned Q12 inputs for ln(y)
    input  logic [159:0] y_q12_flat,

    // 10 signed Q12 EML outputs
    output logic [319:0] eml_q12_flat,
    output logic [9:0]   invalid_mask,
    output logic         busy,
    output logic         done
);

    wire [319:0] exp_result;
    wire [319:0] ln_result;

    wire [9:0] exp_invalid;
    wire [9:0] ln_invalid;

    wire exp_busy;
    wire ln_busy;
    wire exp_done;
    wire ln_done;

    // Existing EXP hardware
    pb2_cordic_exp_parallel_10ch u_exp (
        .clk(clk),
        .resetn(resetn),
        .start(start),
        .in_q12_flat(x_q12_flat),
        .exp_q12_flat(exp_result),
        .invalid_mask(exp_invalid),
        .busy(exp_busy),
        .done(exp_done)
    );

    // Existing LN hardware
    pb2_cordic_ln_parallel_10ch u_ln (
        .clk(clk),
        .resetn(resetn),
        .start(start),
        .a_q12_flat(y_q12_flat),
        .ln_q12_flat(ln_result),
        .invalid_mask(ln_invalid),
        .busy(ln_busy),
        .done(ln_done)
    );

    assign busy = exp_busy | ln_busy;
    assign done = exp_done & ln_done;

    generate
        for (genvar ch = 0; ch < 10; ch++) begin : g_eml

            assign invalid_mask[ch] =
                exp_invalid[ch] | ln_invalid[ch];

            assign eml_q12_flat[ch*32 +: 32] =
                invalid_mask[ch]
                ? 32'd0
                : (
                    $signed(exp_result[ch*32 +: 32])
                    -
                    $signed(ln_result[ch*32 +: 32])
                );

        end
    endgenerate

endmodule
