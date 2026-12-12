// Lab 3 testbench - prints a small "TCF" for the measured window.
`timescale 1ns/1ps
module tb;
  localparam real PERIOD   = 10.0;     // 100 MHz
  localparam real T_START  = 100.0;    // measurement window (ns)
  localparam real T_END    = 40100.0;  // 4000 clock cycles

  reg  clk = 1'b0;
  reg  rst_n;
  reg  a_in = 0, b_in = 0, c_in = 0;
  wire [3:0] cnt;
  wire a, b, c, c2, y_ind, y_corr, en8, gclk;

  activity_lab dut (.clk(clk), .rst_n(rst_n), .a_in(a_in), .b_in(b_in), .c_in(c_in),
    .cnt(cnt), .a(a), .b(b), .c(c), .c2(c2), .y_ind(y_ind), .y_corr(y_corr), .en8(en8), .gclk(gclk));

  always #(PERIOD/2) clk = ~clk;

  // Three independent xorshift32 generators (same results in every simulator).
  reg [31:0] r1 = 32'h1234_5678, r2 = 32'h9E37_79B9, r3 = 32'h0BAD_F00D;
  function [31:0] xs(input [31:0] x);
    reg [31:0] t;
    begin t = x ^ (x << 13); t = t ^ (t >> 17); xs = t ^ (t << 5); end
  endfunction
  always @(negedge clk) begin
    r1 = xs(r1);  r2 = xs(r2);  r3 = xs(r3);
    a_in = r1[31];  b_in = r2[31];  c_in = r3[31];
  end

  // ---- activity monitor ----------------------------------------------------
  localparam N = 9;
  reg  [N-1:0] sig;
  always @* sig = {clk, gclk, cnt[0], cnt[3], a, y_ind, y_corr, en8, c};
  reg  [N-1:0] prev;
  integer  toggles [0:N-1];
  real     high_t  [0:N-1];
  real     last_t;
  integer  k;
  initial for (k = 0; k < N; k = k + 1) begin toggles[k] = 0; high_t[k] = 0.0; end

  always @(sig) begin
    if ($realtime > T_START && $realtime <= T_END) begin
      for (k = 0; k < N; k = k + 1) begin
        if (prev[k] === 1'b1) high_t[k] = high_t[k] + ($realtime - last_t);
        if (sig[k] !== prev[k]) toggles[k] = toggles[k] + 1;
      end
      last_t = $realtime;
    end
    prev = sig;
  end
  initial begin
    #(T_START); last_t = T_START; prev = sig;
  end

  task row(input [8*8-1:0] name, input integer i);
    real win; win = T_END - T_START;
    $display("%8s %8d   %8.4f    %6.3f      %5.3f", name, toggles[i], toggles[i] / win,
             toggles[i] / (win / PERIOD), high_t[i] / win);
  endtask

  initial #500 $dumpoff;   // dump.vcd keeps 0-500 ns; the table below covers the whole window

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    rst_n = 1'b0;
    #22 rst_n = 1'b1;
    #(T_END + 20 - 22);
    // close the high-time bucket at T_END
    for (k = 0; k < N; k = k + 1) if (prev[k] === 1'b1) high_t[k] = high_t[k] + (T_END - last_t);
    $display("Window %0.0f-%0.0f ns (%0.0f clock cycles)", T_START, T_END, (T_END - T_START) / PERIOD);
    $display("     net  toggles  rate(/ns)  per-cycle  probability(=1)");
    row("clk", 8); row("gclk", 7); row("cnt[0]", 6); row("cnt[3]", 5); row("a", 4);
    row("c", 0); row("y_ind", 3); row("y_corr", 2); row("en8", 1);
    $finish;
  end
endmodule
