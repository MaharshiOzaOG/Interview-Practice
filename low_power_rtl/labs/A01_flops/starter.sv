// Lab A01 · Four kinds of flip-flop: YOUR CODE
// Fill in each TODO. Run: ./run.sh A01

// Step 1: q follows d on every rising edge
module dff_plain (input logic clk, d, output logic q);
  // TODO
endmodule

// Step 2: reset (active low) checked only at the clock edge
module dff_sync_reset (input logic clk, rst_n, d, output logic q);
  // TODO
endmodule

// Step 3: reset acts immediately
module dff_async_reset (input logic clk, rst_n, d, output logic q);
  // TODO
endmodule

// Step 4: async reset + load only when en = 1
module dff_enable (input logic clk, rst_n, en, d, output logic q);
  // TODO
endmodule
