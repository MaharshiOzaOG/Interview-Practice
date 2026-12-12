// Lab 4 testbench - each input toggles with the lecture's rate (per ns).
`timescale 1ns/1ps
module tb;
  localparam integer STEPS = 20000;          // 20 us, one decision per ns
  reg  a = 0, b = 0, c = 0, d = 0;
  wire n1, n2, y, m1, m2, z;

  adr_lab dut (.a(a), .b(b), .c(c), .d(d), .n1(n1), .n2(n2), .y(y), .m1(m1), .m2(m2), .z(z));

  // xorshift32: toggle when the random number is below rate * 2^32
  reg [31:0] r1 = 32'h52E6_B439, r2 = 32'hF2A7_4DE5, r3 = 32'hA6A3_A451, r4 = 32'hD23F_0825;
  function [31:0] xs(input [31:0] x);
    reg [31:0] t;
    begin t = x ^ (x << 13); t = t ^ (t >> 17); xs = t ^ (t << 5); end
  endfunction
  localparam [31:0] P100 = 32'd429496730;    // 0.100 * 2^32
  localparam [31:0] P050 = 32'd214748365;    // 0.050 * 2^32
  localparam [31:0] P025 = 32'd107374182;    // 0.025 * 2^32

  // Count toggles by sampling once per 1 ns step, half a step after the inputs
  // move (zero-delay simulation can show zero-width "delta" pulses; real
  // toggles are what a TCF/SAIF from a zero-delay run would hold).
  integer ta = 0, tb_ = 0, tc = 0, td = 0;
  integer tn1 = 0, tn2 = 0, ty = 0, tm1 = 0, tm2 = 0, tz = 0, mismatch = 0;
  reg [9:0] s_now, s_old;
  task sample;
    begin
      s_now = {a, b, c, d, n1, n2, y, m1, m2, z};
      ta  = ta  + (s_now[9] ^ s_old[9]);  tb_ = tb_ + (s_now[8] ^ s_old[8]);
      tc  = tc  + (s_now[7] ^ s_old[7]);  td  = td  + (s_now[6] ^ s_old[6]);
      tn1 = tn1 + (s_now[5] ^ s_old[5]);  tn2 = tn2 + (s_now[4] ^ s_old[4]);
      ty  = ty  + (s_now[3] ^ s_old[3]);  tm1 = tm1 + (s_now[2] ^ s_old[2]);
      tm2 = tm2 + (s_now[1] ^ s_old[1]);  tz  = tz  + (s_now[0] ^ s_old[0]);
      if (y !== z) mismatch = mismatch + 1;
      s_old = s_now;
    end
  endtask

  integer i;
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb);
    #0.5 s_old = {a, b, c, d, n1, n2, y, m1, m2, z};
    for (i = 0; i < STEPS; i = i + 1) begin
      #0.5;
      r1 = xs(r1); r2 = xs(r2); r3 = xs(r3); r4 = xs(r4);
      a <= (r1 < P100) ? ~a : a;      // all four inputs move together
      b <= (r2 < P050) ? ~b : b;
      c <= (r3 < P050) ? ~c : c;
      d <= (r4 < P025) ? ~d : d;
      #0.5 sample;
      if (i == 400) $dumpoff;         // keep dump.vcd small: first 400 ns only
    end
    $display("Input toggles/ns : a=%.3f b=%.3f c=%.3f d=%.3f", ta*1.0/STEPS, tb_*1.0/STEPS, tc*1.0/STEPS, td*1.0/STEPS);
    $display("BEFORE ADR  n1=%0d n2=%0d y=%0d   internal (n1+n2) = %0d", tn1, tn2, ty, tn1 + tn2);
    $display("AFTER  ADR  m1=%0d m2=%0d z=%0d   internal (m1+m2) = %0d", tm1, tm2, tz, tm1 + tm2);
    $display("Output mismatches y vs z: %0d (must be 0: same function)", mismatch);
    $display("Net switching, equal load per net: after/before = %.2f", (tm1 + tm2 + tz) * 1.0 / (tn1 + tn2 + ty));
    $finish;
  end
endmodule
