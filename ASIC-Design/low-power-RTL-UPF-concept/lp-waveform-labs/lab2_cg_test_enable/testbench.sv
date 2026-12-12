// Lab 2 testbench - set BUG to 1 (broken) or 0 (fixed), run, open the waveform.
`timescale 1ns/1ps
module tb;
  localparam BUG = 1;

  reg        clk = 1'b0;
  reg        rst_n;
  reg        func_en = 1'b0;
  reg        scan_en = 1'b0;
  reg        scan_in = 1'b0;
  reg  [7:0] d = 8'h00;
  wire       gclk, scan_out;
  wire [7:0] r;

  scan_bank #(.BUG(BUG)) dut (.clk(clk), .rst_n(rst_n), .func_en(func_en),
    .scan_en(scan_en), .scan_in(scan_in), .d(d), .gclk(gclk), .scan_out(scan_out), .r(r));

  always #5 clk = ~clk;                       // rising edges at 5, 15, 25 ...

  localparam [7:0] PATTERN = 8'b1011_0010;    // shifted in MSB first
  reg [7:0] seen;
  integer i;

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #12 rst_n = 1'b1;

    // Mission mode: load 8'h5A once (func_en high for one cycle).
    @(negedge clk) begin d = 8'h5A; func_en = 1'b1; end
    @(negedge clk) func_en = 1'b0;
    repeat (2) @(negedge clk);

    // Test mode: shift PATTERN in. Mission logic is idle, so func_en stays 0.
    $display("%0d ns: scan shift starts (scan_en=1, func_en=0)", $time);
    scan_en = 1'b1;
    for (i = 7; i >= 0; i = i - 1) begin
      scan_in = PATTERN[i];
      @(negedge clk);
    end
    // Shift it back out and look at scan_out.
    for (i = 7; i >= 0; i = i - 1) begin
      seen[i] = scan_out;
      scan_in = 1'b0;
      @(negedge clk);
    end
    scan_en = 1'b0;
    if (seen === PATTERN) $display("PASS: scan_out returned %b", seen);
    else                  $display("FAIL: shifted in %b, scan_out returned %b", PATTERN, seen);
    #20 $finish;
  end
endmodule
