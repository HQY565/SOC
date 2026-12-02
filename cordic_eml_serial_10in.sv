`timescale 1ns/1ps

// One EML lane = one EXP CORDIC + one LN CORDIC.
// The lane is reused SEQUENTIALLY for 10 (x,y) pairs.
// Identical software-visible ports to 10-channel parallel EML core.
// x_q12_flat: ten signed Q12 values (16 bits each)
// y_q12_flat: ten unsigned Q12 values (16 bits each)
// eml_q12_flat: ten signed Q12 results (32 bits each)
// DONE sticky until a new accepted START; BUSY asserted during all 10 items.
module cordic_eml_serial_10in (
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
    typedef enum logic [1:0] {
        S_IDLE     = 2'd0,
        S_KICK     = 2'd1,
        S_DROP     = 2'd2,
        S_WAIT     = 2'd3
    } state_t;

    state_t state;
    logic [3:0] index;
    logic lane_start;

    wire [15:0] lane_x = x_q12_flat[index * 16 +: 16];
    wire [15:0] lane_y = y_q12_flat[index * 16 +: 16];

    wire [31:0] exp_q12;
    wire [31:0] ln_q12;
    wire [0:0]  exp_invalid;
    wire [0:0]  ln_invalid;
    wire exp_busy, ln_busy;
    wire exp_done, ln_done;

    cordic_exp_single u_exp (
        .clk(clk), .resetn(resetn), .start(lane_start),
        .in_q12_flat(lane_x), .exp_q12_flat(exp_q12),
        .invalid_mask(exp_invalid), .busy(exp_busy), .done(exp_done)
    );

    cordic_ln_single u_ln (
        .clk(clk), .resetn(resetn), .start(lane_start),
        .a_q12_flat(lane_y), .ln_q12_flat(ln_q12),
        .invalid_mask(ln_invalid), .busy(ln_busy), .done(ln_done)
    );

    always_ff @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state          <= S_IDLE;
            index          <= 4'd0;
            lane_start     <= 1'b0;
            busy           <= 1'b0;
            done           <= 1'b0;
            invalid_mask   <= 10'd0;
            eml_q12_flat   <= 320'd0;
        end else begin
            lane_start <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (start && !busy) begin
                        index          <= 4'd0;
                        invalid_mask   <= 10'd0;
                        eml_q12_flat   <= 320'd0;
                        done           <= 1'b0;
                        busy           <= 1'b1;
                        state          <= S_KICK;
                    end
                end

                // One-cycle pulse to BOTH single-channel kernels.
                S_KICK: begin
                    lane_start <= 1'b1;
                    state      <= S_DROP;
                end
                S_DROP: begin
                    // Both kernels accept the pulse on this rising edge.
                    lane_start <= 1'b0;
                    state      <= S_WAIT;
                end

                S_WAIT: begin
                    // Do not mistake the previous item's sticky DONE for this
                    // item's DONE: it was cleared by S_DROP's START edge.
                    if (exp_done && ln_done) begin
                        invalid_mask[index] <= exp_invalid[0] | ln_invalid[0];
                        if (exp_invalid[0] || ln_invalid[0])
                            eml_q12_flat[index*32 +: 32] <= 32'd0;
                        else
                            eml_q12_flat[index*32 +: 32] <=
                                $signed(exp_q12) - $signed(ln_q12);

                        if (index == 4'd9) begin
                            busy  <= 1'b0;
                            done  <= 1'b1;
                            state <= S_IDLE;
                        end else begin
                            index <= index + 4'd1;
                            state <= S_KICK;
                        end
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
