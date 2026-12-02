// Lab A04 · SOLUTION

module add4_1stage (input  logic clk,
                    input  logic [7:0] a, b, c, d,
                    output logic [9:0] y);
  always_ff @(posedge clk)
    y <= a + b + c + d;          // 2 adders deep
endmodule

module add4_2stage (input  logic clk, rst_n, valid_in,
                    input  logic [7:0] a, b, c, d,
                    output logic valid_out,
                    output logic [9:0] y);
  logic [8:0] s_ab, s_cd;
  logic       v1;

  // Stage 1: two adders side by side (1 adder deep)
  always_ff @(posedge clk) begin
    s_ab <= a + b;
    s_cd <= c + d;
  end

  // Stage 2: one adder
  always_ff @(posedge clk)
    y <= s_ab + s_cd;

  // Valid travels with the data. Control → needs reset.
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      v1        <= 1'b0;
      valid_out <= 1'b0;
    end else begin
      v1        <= valid_in;
      valid_out <= v1;
    end
endmodule
