// Lab B05 · SOLUTION: same behaviour as acc_bad, about 1/3 of the toggles
module acc_good (input  logic        clk, rst_n, valid,
                 input  logic [15:0] din,
                 output logic        out_valid,
                 output logic [17:0] out);
  logic [15:0] d_q;
  logic        v_q;
  logic [1:0]  cnt;
  logic [17:0] sum;
  logic        last;         // this sample completes a group of 4

  // Fix 1 + 2: load only valid data; datapath → no reset
  always_ff @(posedge clk)
    if (valid) d_q <= din;

  // control flops keep their reset
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) v_q <= 1'b0;
    else        v_q <= valid;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)   cnt <= '0;
    else if (v_q) cnt <= cnt + 1'b1;

  // Fix 2: sum is datapath → no reset
  always_ff @(posedge clk)
    if (v_q) sum <= (cnt == 2'd0) ? {2'b0, d_q} : sum + d_q;

  assign last = v_q && (cnt == 2'd3);

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) out_valid <= 1'b0;
    else        out_valid <= last;

  // Fix 3: hold the output between results (no forced zero)
  always_ff @(posedge clk)
    if (last) out <= sum + d_q;

  // Fix 4: debug counter deleted
endmodule
