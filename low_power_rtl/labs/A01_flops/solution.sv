// Lab A01 · Four kinds of flip-flop: SOLUTION

// Step 1
module dff_plain (input logic clk, d, output logic q);
  always_ff @(posedge clk)
    q <= d;
endmodule

// Step 2: rst_n is NOT in the @(...) list → only looked at on a clock edge
module dff_sync_reset (input logic clk, rst_n, d, output logic q);
  always_ff @(posedge clk)
    if (!rst_n) q <= 1'b0;
    else        q <= d;
endmodule

// Step 3: "or negedge rst_n" → the block also wakes up when reset falls
module dff_async_reset (input logic clk, rst_n, d, output logic q);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) q <= 1'b0;
    else        q <= d;
endmodule

// Step 4: no final else → q simply keeps its value when en = 0
module dff_enable (input logic clk, rst_n, en, d, output logic q);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)  q <= 1'b0;
    else if (en) q <= d;
endmodule
