`timescale 1ns/1ps

// EML(x,y) = exp(x) - ln(y), ten channels in parallel.
// Reuses the already verified pb2_cordic_eml_parallel_10ch core.
// This is a simple simulation MMIO request/response adapter,
// NOT a native APB or AXI slave.
// Base address: 0x6001_0000
//   +0x00..+0x24 : W X[0..9] signed 16-bit Q12, 32-bit sign-extended
//   +0x40..+0x64 : W Y[0..9] unsigned 16-bit Q12, 32-bit zero-extended
//   +0x80        : W START = 1
//   +0x84        : R STATUS {30'b0,BUSY,DONE}
//   +0x88        : R INVALID[9:0]
//   +0x100..+0x124: R EML[0..9], signed 32-bit Q12 (after DONE)
module pb2_cordic_eml_parallel_10ch_mmio #(
    parameter logic [31:0] BASE = 32'h6001_0000
)(
    input  logic        clk,
    input  logic        resetn,
    input  logic        bus_valid,
    input  logic        bus_write,
    input  logic [31:0] bus_addr,
    input  logic [31:0] bus_wdata,
    output logic        bus_ready,
    output logic        bus_resp_valid,
    input  logic        bus_resp_ready,
    output logic [31:0] bus_rdata,
    output logic        bus_error,
    output logic        busy,
    output logic        done_sticky,
    output logic [31:0] report_word,
    output logic        report_we
);
    logic [15:0] x_q12 [0:9];
    logic [15:0] y_q12 [0:9];
    wire  [159:0] x_flat;
    wire  [159:0] y_flat;
    wire  [319:0] eml_flat;
    wire  [31:0] eml_words [0:9];
    wire  [9:0] invalid_mask;

    logic start_pulse;
    logic resp_pending;
    wire [31:0] offset = bus_addr - BASE;

    assign bus_ready      = resetn && !resp_pending;
    assign bus_resp_valid = resp_pending;

    generate
        for (genvar g = 0; g < 10; g = g + 1) begin : g_pack
            assign x_flat[g*16 +: 16] = x_q12[g];
            assign y_flat[g*16 +: 16] = y_q12[g];
            assign eml_words[g] = eml_flat[g*32 +: 32];
        end
    endgenerate

    pb2_cordic_eml_parallel_10ch u_eml (
        .clk(clk), .resetn(resetn), .start(start_pulse),
        .x_q12_flat(x_flat), .y_q12_flat(y_flat),
        .eml_q12_flat(eml_flat), .invalid_mask(invalid_mask),
        .busy(busy), .done(done_sticky)
    );

    always_ff @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            start_pulse <= 1'b0;
            report_word <= 0;
            report_we <= 0;
            resp_pending <= 1'b0;
            bus_rdata <= 32'd0;
            bus_error <= 1'b0;
            for (int k = 0; k < 10; k = k + 1) begin
                x_q12[k] <= 16'd0;
                y_q12[k] <= 16'd0;
            end
        end
        else begin
            start_pulse <= 1'b0;
            report_we <= 0;
            if (resp_pending) begin
                if (bus_resp_ready)
                    resp_pending <= 1'b0;
            end
            else if (bus_valid && bus_ready) begin
                resp_pending <= 1'b1;
                bus_rdata <= 32'd0;
                bus_error <= 1'b0;

                // X input bank: signed 16-bit Q12
                if (bus_addr >= BASE &&
                    offset <= 32'h24 && offset[1:0] == 2'b00) begin
                    if (bus_write && !busy && !start_pulse &&
                        bus_wdata[31:16] == {16{bus_wdata[15]}})
                        x_q12[offset[5:2]] <= bus_wdata[15:0];
                    else
                        bus_error <= 1'b1;
                end

                // Y input bank: unsigned 16-bit Q12
                else if (bus_addr >= BASE &&
                         offset >= 32'h40 && offset <= 32'h64 &&
                         offset[1:0] == 2'b00) begin
                    if (bus_write && !busy && !start_pulse &&
                        bus_wdata[31:16] == 16'd0)
                        y_q12[offset[5:2]] <= bus_wdata[15:0];
                    else
                        bus_error <= 1'b1;
                end

                // Identification and CPU self-test feedback. No write to the core.
                else if (offset == 32'h8c && !bus_write)
                    bus_rdata <= 32'h454d4c31;
                else if (offset == 32'h90) begin
                    if (bus_write) begin
                        report_word <= bus_wdata;
                        report_we <= 1;
                    end else bus_rdata <= report_word;
                end
                else if (bus_addr >= BASE && offset == 32'h80) begin
                    if (bus_write && bus_wdata == 32'd1 &&
                        !busy && !start_pulse)
                        start_pulse <= 1'b1;
                    else
                        bus_error <= 1'b1;
                end

                else if (bus_addr >= BASE && offset == 32'h84) begin
                    if (!bus_write)
                        bus_rdata <= {30'd0, busy, done_sticky};
                    else
                        bus_error <= 1'b1;
                end

                else if (bus_addr >= BASE && offset == 32'h88) begin
                    if (!bus_write)
                        bus_rdata <= {22'd0, invalid_mask};
                    else
                        bus_error <= 1'b1;
                end

                else if (bus_addr >= BASE &&
                         offset >= 32'h100 && offset <= 32'h124 &&
                         offset[1:0] == 2'b00) begin
                    if (!bus_write && done_sticky)
                        bus_rdata <= eml_words[offset[5:2]];
                    else begin
                        bus_error <= 1'b1;
                        bus_rdata <= 32'hDEAD_BEEF;
                    end
                end

                else
                    bus_error <= 1'b1;
            end
        end
    end
endmodule
