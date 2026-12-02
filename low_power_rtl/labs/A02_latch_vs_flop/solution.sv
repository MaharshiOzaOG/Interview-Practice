// Lab A02 · SOLUTION

module d_latch (input logic en, d, output logic q);
  always_latch
    if (en) q = d;
endmodule

module d_flop (input logic clk, d, output logic q);
  always_ff @(posedge clk)
    q <= d;
endmodule

module mux_fixed (input logic [1:0] sel, input logic a, b, output logic y);
  always_comb begin
    y = 1'b0;                     // default first → no path leaves y unassigned
    if      (sel == 2'd0) y = a;
    else if (sel == 2'd1) y = b;
  end
endmodule
