// Lab B05 · YOUR CODE: a copy of acc_bad. Fix the 4 power problems.
// Run: ./run.sh B05
// Adds up every group of 4 VALID samples and outputs the sum.
module acc_good (input  logic        clk, rst_n, valid,
                input  logic [15:0] din,
                output logic        out_valid,
                output logic [17:0] out);
  logic [15:0] d_q;
  logic        v_q;
  logic [1:0]  cnt;
  logic [17:0] sum;
  logic [31:0] dbg_cycles;

  // input register
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) d_q <= '0;
    else        d_q <= din;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) v_q <= 1'b0;
    else        v_q <= valid;

  // count samples and add them up
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      cnt <= '0;
      sum <= '0;
    end else if (v_q) begin
      cnt <= cnt + 1'b1;
      sum <= (cnt == 2'd0) ? {2'b0, d_q} : sum + d_q;
    end

  // output
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      out_valid <= 1'b0;
      out       <= '0;
    end else begin
      out_valid <= v_q && (cnt == 2'd3);
      out       <= (v_q && cnt == 2'd3) ? sum + d_q : '0;
    end

  // debug cycle counter
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) dbg_cycles <= '0;
    else        dbg_cycles <= dbg_cycles + 1'b1;
endmodule
