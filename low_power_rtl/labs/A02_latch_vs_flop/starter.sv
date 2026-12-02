// Lab A02 · YOUR CODE.  Run: ./run.sh A02

// Step 1: transparent while en = 1, holds while en = 0
module d_latch (input logic en, d, output logic q);
  // TODO
endmodule

// Step 2: plain flop
module d_flop (input logic clk, d, output logic q);
  // TODO
endmodule

// Step 3: this is the BUGGY code. Fix it so y = 0 when sel is 2 or 3.
module mux_fixed (input logic [1:0] sel, input logic a, b, output logic y);
  always @* begin
    if      (sel == 2'd0) y = a;
    else if (sel == 2'd1) y = b;
  end
endmodule
