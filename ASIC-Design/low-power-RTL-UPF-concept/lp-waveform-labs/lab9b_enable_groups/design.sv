`timescale 1ns/1ps
// Lab 9B - How many power-switch enable groups, and how much stagger?
// Follows Lab 9 and the round-1 interview question: "Why not one enable bit for
// the whole domain? If we use more bits and stagger them, what does it cost?"
//
// The domain has 16 rows of switch cells. The PSM drives G enable groups
// (G = 1, 2, 4, 8 or 16), each group switching 16/G rows, and waits D cycles
// between one group and the next. After the last group it waits for the rail
// to reach 95% and raises pwr_good.
//
// A very simple rail model, one step per clock (all numbers are integers):
//   v_rail : virtual rail voltage in mV, 0 .. 1000 (VDD = 1000 mV)
//   i_rush : current through the switches this cycle, arbitrary units
//   i_rush = rows_on * (1000 - v_rail) / 16     (more rows on = lower resistance;
//                                                 current falls as the rail fills)
//   v_rail = v_rail + i_rush / 2                 (the domain capacitance charges)
// One row alone charges slowly with a small current. All 16 rows at once
// charge fast with a current spike: that spike is the rush current.

module rail_model (
  input  wire        clk, rst_n,
  input  wire [4:0]  rows_on,          // 0 .. 16 rows closed
  output reg  [10:0] v_rail,           // mV
  output wire [10:0] i_rush            // current this cycle
);
  wire [15:0] prod = rows_on * (16'd1000 - v_rail);   // 16 bits: up to 16 x 1000
  assign i_rush = prod[14:4];                            // divide by 16
  always @(posedge clk or negedge rst_n)
    if (!rst_n) v_rail <= 11'd0;
    else        v_rail <= v_rail + (i_rush >> 1);
endmodule

// PSM side: G enable groups, D cycles apart. Registered outputs only.
module sw_groups #(parameter G = 4, parameter D = 2) (
  input  wire         clk, rst_n, wake,
  input  wire [10:0]  v_rail,
  output reg  [G-1:0] grp_en,          // one wire per group: G nets to route
  output reg          pwr_good,
  output reg  [7:0]   latency          // cycles from wake to pwr_good
);
  localparam ROWS_PER_GRP = 16 / G;
  reg [1:0] st;                         // 0 idle, 1 ramp, 2 settle, 3 good
  reg [4:0] gidx;                       // next group to turn on
  reg [3:0] dly;
  reg       counting;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      grp_en <= {G{1'b0}}; pwr_good <= 1'b0; st <= 2'd0; gidx <= 5'd0; dly <= 4'd0;
      latency <= 8'd0; counting <= 1'b0;
    end else begin
      if (counting) latency <= latency + 8'd1;
      case (st)
        2'd0: if (wake) begin st <= 2'd1; gidx <= 5'd0; dly <= 4'd0; counting <= 1'b1; end
        2'd1: if (dly == 4'd0) begin
                grp_en[gidx] <= 1'b1;
                if (gidx == G-1) st <= 2'd2;
                gidx <= gidx + 5'd1;
                dly  <= D - 1;
              end else dly <= dly - 4'd1;
        2'd2: if (v_rail >= 11'd950) begin pwr_good <= 1'b1; counting <= 1'b0; st <= 2'd3; end
        default: ;
      endcase
    end
endmodule

// One domain = PSM + switch rows + rail.
module domain #(parameter G = 4, parameter D = 2) (
  input  wire        clk, rst_n, wake,
  output wire [10:0] v_rail, i_rush,
  output wire        pwr_good,
  output wire [7:0]  latency,
  output reg  [4:0]  rows_on
);
  wire [G-1:0] grp_en;
  integer k;
  always @* begin
    rows_on = 5'd0;
    for (k = 0; k < G; k = k + 1) rows_on = rows_on + (grp_en[k] ? 16 / G : 0);
  end
  sw_groups #(.G(G), .D(D)) u_psm (.clk(clk), .rst_n(rst_n), .wake(wake), .v_rail(v_rail),
    .grp_en(grp_en), .pwr_good(pwr_good), .latency(latency));
  rail_model u_rail (.clk(clk), .rst_n(rst_n), .rows_on(rows_on), .v_rail(v_rail), .i_rush(i_rush));
endmodule
