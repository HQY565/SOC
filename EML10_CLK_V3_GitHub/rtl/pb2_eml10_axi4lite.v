`timescale 1ns/1ps
// AXI4-Lite 32-bit target for pb2_cordic_eml_parallel_10ch_mmio.
// Upstream decoder selects exactly one 4 KiB page (0x60010000..0x60010FFF).
// Use the local byte offset, regardless of whether the interconnect passes
// an absolute address or a page-relative one. Upper bits are decoded upstream.
// Same clock and active-low reset as the S4 port. No privilege filtering.
module pb2_eml10_axi4lite (
    // Demo ports. CPU_CLK is the Mi-V clock; all AXI signals use ACLK.
    input wire CPU_CLK, input wire CPU_PLL_LOCK, input wire SRAM_READY,
    output wire CPU_RESETN, output wire DIAG_LED,
    input wire ACLK, input wire ARESETN,
    input wire [34:0] AWADDR, input wire [2:0] AWPROT,
    input wire AWVALID, output wire AWREADY,
    input wire [31:0] WDATA, input wire [3:0] WSTRB,
    input wire WVALID, output wire WREADY,
    output reg [1:0] BRESP, output reg BVALID, input wire BREADY,
    input wire [34:0] ARADDR, input wire [2:0] ARPROT,
    input wire ARVALID, output wire ARREADY,
    output reg [31:0] RDATA, output reg [1:0] RRESP,
    output reg RVALID, input wire RREADY
);
    localparam [31:0] BASE = 32'h6001_0000;
    localparam [1:0] OKAY = 2'b00, SLVERR = 2'b10;
    reg have_aw, have_w, have_ar;
    reg [11:0] aw_q, ar_q;
    reg [31:0] data_q;
    reg [3:0] strb_q;
    reg pending, pending_write;
    wire [31:0] report_word;
    wire report_we;
    // Active-low asynchronous assertion, synchronous release after 32 CPU clocks.
    wire qual_n = ARESETN & CPU_PLL_LOCK & SRAM_READY;
    (* async_reg = "true" *) reg [31:0] release_pipe;
    always @(posedge CPU_CLK or negedge qual_n)
        if (!qual_n) release_pipe <= 0;
        else release_pipe <= {release_pipe[30:0],1'b1};
    assign CPU_RESETN = release_pipe[31];

    // Count only recent successful CPU reports, never the mere presence of ACLK.
`ifdef EML_SHORT_TEST
    localparam WATCH_BITS = 13, BLINK_BIT = 7;
`else
    localparam WATCH_BITS = 26, BLINK_BIT = 25;
`endif
    reg [WATCH_BITS-1:0] watchdog;
    reg [BLINK_BIT:0] blink;
    always @(posedge ACLK or negedge ARESETN) begin
        if (!ARESETN) begin
            watchdog <= 0;
            blink <= 0;
        end else begin
            if (report_we) watchdog <= (report_word == 32'hc0de300a) ?
                {WATCH_BITS{1'b1}} : {WATCH_BITS{1'b0}};
            else if (|watchdog) watchdog <= watchdog - 1'b1;
            if (|watchdog) blink <= blink + 1'b1;
            else blink <= 0;
        end
    end
    assign DIAG_LED = blink[BLINK_BIT] & (|watchdog);
    wire mm_ready, mm_resp_valid, mm_error;
    wire [31:0] mm_rdata;

    // One entry per input channel. Address and data can arrive in either order.
    // Output registers hold each response until the corresponding handshake.
    assign AWREADY = ARESETN && !have_aw && !BVALID;
    assign WREADY  = ARESETN && !have_w  && !BVALID;
    assign ARREADY = ARESETN && !have_ar && !RVALID;

    wire wr = have_aw && have_w;
    wire launch = !pending && (wr || have_ar);
    // Zero strobes do nothing. Reject partial register writes without side effects.
    wire local_write = wr && (strb_q != 4'hf);
    wire mm_valid = launch && !local_write;
    wire [31:0] mm_addr = BASE | {20'd0, (wr ? aw_q : ar_q)};
    pb2_cordic_eml_parallel_10ch_mmio #(.BASE(BASE)) u_regs (
        .clk(ACLK), .resetn(ARESETN),
        .bus_valid(mm_valid), .bus_write(wr), .bus_addr(mm_addr),
        .bus_wdata(data_q), .bus_ready(mm_ready),
        .bus_resp_valid(mm_resp_valid), .bus_resp_ready(pending),
        .bus_rdata(mm_rdata), .bus_error(mm_error),
        .busy(), .done_sticky(), .report_word(report_word), .report_we(report_we)
    );

    always @(posedge ACLK or negedge ARESETN) begin
        if (!ARESETN) begin
            have_aw <= 0;
            have_w <= 0;
            have_ar <= 0;
            aw_q <= 0;
            ar_q <= 0;
            data_q <= 0;
            strb_q <= 0;
            pending <= 0;
            pending_write <= 0;
            BVALID <= 0;
            RVALID <= 0;
            BRESP <= OKAY;
            RRESP <= OKAY;
            RDATA <= 0;
        end else begin
            if (AWVALID && AWREADY) begin
                aw_q <= AWADDR[11:0];
                have_aw <= 1;
            end
            if (WVALID && WREADY) begin
                data_q <= WDATA;
                strb_q <= WSTRB;
                have_w <= 1;
            end
            if (ARVALID && ARREADY) begin
                ar_q <= ARADDR[11:0];
                have_ar <= 1;
            end
            if (BVALID && BREADY) BVALID <= 0;
            if (RVALID && RREADY) RVALID <= 0;

            // A paired write wins a tie. A stalled B never blocks a read or vice versa.
            if (launch && local_write) begin
                have_aw <= 0;
                have_w <= 0;
                BVALID <= 1;
                BRESP <= (strb_q == 0) ? OKAY : SLVERR;
            end else if (mm_valid && mm_ready) begin
                pending <= 1;
                pending_write <= wr;
            end else if (pending && mm_resp_valid) begin
                pending <= 0;
                if (pending_write) begin
                    have_aw <= 0;
                    have_w <= 0;
                    BRESP <= mm_error ? SLVERR : OKAY;
                    BVALID <= 1;
                end else begin
                    have_ar <= 0;
                    RDATA <= mm_rdata;
                    RRESP <= mm_error ? SLVERR : OKAY;
                    RVALID <= 1;
                end
            end
        end
    end
endmodule
