// Lab B04 testbench. You don't need to edit this file.
`timescale 1ns/1ps

// The gate: XOR with 1 ns delay. Every input change makes an output event
// (a "transport" delay), so glitches show up just like in real silicon.
module xor2_d (input logic a, b, output logic y);
  initial y = 0;
  always @(a or b) y <= #1 a ^ b;
endmodule

// The CHAIN version, for comparison.
module parity_chain (input logic [7:0] i, output logic p, output logic [6:0] n);
  xor2_d g0 (.a(i[0]), .b(i[1]), .y(n[0]));
  xor2_d g1 (.a(n[0]), .b(i[2]), .y(n[1]));
  xor2_d g2 (.a(n[1]), .b(i[3]), .y(n[2]));
  xor2_d g3 (.a(n[2]), .b(i[4]), .y(n[3]));
  xor2_d g4 (.a(n[3]), .b(i[5]), .y(n[4]));
  xor2_d g5 (.a(n[4]), .b(i[6]), .y(n[5]));
  xor2_d g6 (.a(n[5]), .b(i[7]), .y(n[6]));
  assign p = n[6];
endmodule

module tb;
  logic [7:0] in = 0;
  logic p_chain, p_tree;
  logic [6:0] n_chain, n_tree;

  parity_chain CHAIN (.i(in), .p(p_chain), .n(n_chain));
  parity_tree  TREE  (.i(in), .p(p_tree),  .n(n_tree));

  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  // count EVERY flip, glitches included
  int out_chain = 0, out_tree = 0, all_chain = 0, all_tree = 0;
  always @(p_chain) out_chain++;
  always @(p_tree)  out_tree++;
  always @(n_chain[0] or n_chain[1] or n_chain[2] or n_chain[3] or n_chain[4] or n_chain[5] or n_chain[6]) all_chain++;
  always @(n_tree[0]  or n_tree[1]  or n_tree[2]  or n_tree[3]  or n_tree[4]  or n_tree[5]  or n_tree[6])  all_tree++;

  int errors = 0, needed = 0;
  initial begin
    #20;
    out_chain = 0; out_tree = 0; all_chain = 0; all_tree = 0;
    for (int v = 0; v < 500; v++) begin
      logic old_parity;
      old_parity = ^in;
      in = $urandom;                          // all 8 bits change at once
      if ((^in) != old_parity) needed++;       // the one flip that is actually needed
      #20;                                     // wait for everything to settle
      if (p_tree !== ^in) begin errors++; if (errors < 5) $display("  FAIL  parity of %b should be %b, tree gave %b", in, ^in, p_tree); end
    end
    $display("  500 new input values; the output really needed to change %0d times", needed);
    $display("                        output flips   all-net flips");
    $display("  chain (given)       :    %5d         %5d", out_chain, all_chain);
    $display("  tree  (yours)       :    %5d         %5d", out_tree,  all_tree);
    $display("  glitches on the output: chain %0d, tree %0d", out_chain - needed, out_tree - needed);

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
