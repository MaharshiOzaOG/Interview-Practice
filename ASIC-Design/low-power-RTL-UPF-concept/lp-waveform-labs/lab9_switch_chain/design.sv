`timescale 1ns/1ps
// Lab 9 - Power switches: daisy chain, rush current, crossed stage outputs
// Lecture link: 3-2 (rush current: turning a domain on draws a large current,
// an instantaneous IR drop), 7 (Conformal Verify "Power Switch Check": two-stage
// switch cell, stage 1 = weak/trickle, stage 2 = main; "switch outputs between
// switches are crossed"; CPF define_power_switch_cell -stage_1_enable Ri
// -stage_1_output Ro -stage_2_enable Ei -stage_2_output Eo).
//
// 8 switch cells. Each stage passes its enable to the next cell one clock later.
// MODE = 0 : correct daisy chains: Ro(i) -> Ri(i+1), Eo(i) -> Ei(i+1)
// MODE = 1 : no chain: every cell's Ri gets PR and every Ei gets PE directly
// MODE = 2 : crossed: Ro(i) -> Ei(i+1), Eo(i) -> Ri(i+1)   (the slide's error)

module switch_cell (
  input  wire clk, rst_n,
  input  wire ri, ei,          // stage-1 (trickle) and stage-2 (main) enables
  output reg  ro, eo           // buffered copies for the next cell
);
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin ro <= 1'b0; eo <= 1'b0; end
    else        begin ro <= ri;   eo <= ei;   end
  // In this model a stage is ON when its output is 1.
endmodule

module switch_chain #(parameter MODE = 0, parameter N = 8) (
  input  wire         clk, rst_n,
  input  wire         pr, pe,               // from the PMU
  output wire [N-1:0] ro, eo,               // stage-1 / stage-2 state per cell
  output wire         ack1, ack2            // last cell's stage outputs
);
  wire [N-1:0] ri, ei;
  genvar i;
  generate for (i = 0; i < N; i = i + 1) begin : g_cell
    if (i == 0 || MODE == 1) begin : g_head
      assign ri[i] = pr;
      assign ei[i] = pe;
    end else if (MODE == 0) begin : g_chain
      assign ri[i] = ro[i-1];
      assign ei[i] = eo[i-1];
    end else begin : g_crossed
      assign ri[i] = eo[i-1];
      assign ei[i] = ro[i-1];
    end
    switch_cell u_sw (.clk(clk), .rst_n(rst_n), .ri(ri[i]), .ei(ei[i]), .ro(ro[i]), .eo(eo[i]));
  end endgenerate
  assign ack1 = ro[N-1];
  assign ack2 = eo[N-1];
endmodule

// PMU: trickle chain first, wait for ack1, then main chain, wait for ack2.
module pmu_sw (
  input  wire clk, rst_n, wake, ack1, ack2,
  output reg  pr, pe, pwr_good, timeout
);
  reg [1:0] st;
  reg [4:0] tmr;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin pr <= 0; pe <= 0; pwr_good <= 0; timeout <= 0; st <= 0; tmr <= 0; end
    else case (st)
      2'd0: if (wake) begin pr <= 1'b1; st <= 2'd1; tmr <= 0; end
      2'd1: if (ack1) begin pe <= 1'b1; st <= 2'd2; tmr <= 0; end
            else if (tmr == 5'd20) timeout <= 1'b1;
            else tmr <= tmr + 5'd1;
      2'd2: if (ack2) begin pwr_good <= 1'b1; st <= 2'd3; end
            else if (tmr == 5'd20) timeout <= 1'b1;
            else tmr <= tmr + 5'd1;
      default: ;
    endcase
endmodule

module sw_lab #(parameter MODE = 0) (
  input  wire       clk, rst_n, wake,
  output wire       pr, pe, ack1, ack2, pwr_good, timeout,
  output wire [7:0] ro, eo,
  output reg  [3:0] turning_on,     // stages that switched on this cycle (rush proxy)
  output wire [3:0] mains_on        // main stages already on
);
  pmu_sw u_pmu (.clk(clk), .rst_n(rst_n), .wake(wake), .ack1(ack1), .ack2(ack2),
    .pr(pr), .pe(pe), .pwr_good(pwr_good), .timeout(timeout));
  switch_chain #(.MODE(MODE)) u_chain (.clk(clk), .rst_n(rst_n), .pr(pr), .pe(pe),
    .ro(ro), .eo(eo), .ack1(ack1), .ack2(ack2));

  reg [7:0] ro_d, eo_d;
  integer k;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin ro_d <= 0; eo_d <= 0; end
    else begin ro_d <= ro; eo_d <= eo; end
  always @* begin
    turning_on = 0;
    for (k = 0; k < 8; k = k + 1)
      turning_on = turning_on + (ro[k] & ~ro_d[k]) + (eo[k] & ~eo_d[k]);
  end
  assign mains_on = eo[0] + eo[1] + eo[2] + eo[3] + eo[4] + eo[5] + eo[6] + eo[7];
endmodule
