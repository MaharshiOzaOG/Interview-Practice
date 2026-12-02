// Lab B01 · SOLUTION

module bin_cnt (input logic clk, rst_n, output logic [2:0] q);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) q <= '0;
    else        q <= q + 3'd1;
endmodule

module onehot_cnt (input logic clk, rst_n, output logic [7:0] q);
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) q <= 8'b0000_0001;
    else        q <= {q[6:0], q[7]};          // rotate left
endmodule

module gray_cnt (input logic clk, rst_n, output logic [2:0] g);
  logic [2:0] bin, bin_next;
  assign bin_next = bin + 3'd1;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      bin <= '0;
      g   <= '0;
    end else begin
      bin <= bin_next;
      g   <= bin_next ^ (bin_next >> 1);      // binary → Gray
    end
endmodule
