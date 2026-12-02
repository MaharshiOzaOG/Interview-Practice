// Lab B04 · SOLUTION
`timescale 1ns/1ps
module parity_tree (input  logic [7:0] i,
                    output logic       p,
                    output logic [6:0] n);
  // Level 1
  xor2_d g0 (.a(i[0]), .b(i[1]), .y(n[0]));
  xor2_d g1 (.a(i[2]), .b(i[3]), .y(n[1]));
  xor2_d g2 (.a(i[4]), .b(i[5]), .y(n[2]));
  xor2_d g3 (.a(i[6]), .b(i[7]), .y(n[3]));
  // Level 2
  xor2_d g4 (.a(n[0]), .b(n[1]), .y(n[4]));
  xor2_d g5 (.a(n[2]), .b(n[3]), .y(n[5]));
  // Level 3
  xor2_d g6 (.a(n[4]), .b(n[5]), .y(n[6]));

  assign p = n[6];
endmodule
