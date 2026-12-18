`timescale 1ns/1ps
// Lab 12 - Power-aware coverage: the bugs live in the bins you did not hit
// Guide link: course guide §17.3 (power-aware coverage).
//
// A PMU for one switchable domain. Power-down: ISO (2 cycles to drain traffic)
// -> OFF (switch off) -> SLEEP. Power-up: ON (wait ack) -> RST -> REL -> RUN.
// Two corner cases a directed test rarely reaches:
//   a wake request that arrives DURING power-down (in ISO or OFF)
//   a chip reset that arrives while the domain is OFF
//
// BUG = 1 : the obvious PMU.
//           - a wake in ISO or OFF is ignored (the pulse is lost)
//           - reset puts the PMU straight into RUN: switch on and isolation
//             released in the same instant, while the domain is still ramping
// BUG = 0 : the fixed PMU.
//           - a wake in ISO or OFF aborts the power-down:
//             ISO -> REL (power never went off) or OFF -> ON (power-up at once)
//           - reset starts in ON with isolation set, so power-up runs the full sequence

module pmu_cov #(parameter BUG = 1) (
  input  wire clk, rst_n, sleep_req, wake_req, pwr_ack,
  output reg  iso_en, sw_en, pd_rst_n,
  output reg  [2:0] state
);
  localparam RUN = 3'd0, ISO = 3'd1, OFF = 3'd2, SLEEP = 3'd3, ON = 3'd4, RST = 3'd5, REL = 3'd6;
  reg [1:0] drain;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      sw_en <= 1'b1; pd_rst_n <= 1'b1; drain <= 2'd0;
      if (BUG) begin state <= RUN; iso_en <= 1'b0; end      // "the domain is on after reset"
      else     begin state <= ON;  iso_en <= 1'b1; end      // run the power-up sequence
    end else begin
      case (state)
        RUN:   if (sleep_req) begin iso_en <= 1'b1; drain <= 2'd2; state <= ISO; end
        ISO:   if (!BUG && wake_req) state <= REL;  // abort: power never went off
               else if (drain != 0) drain <= drain - 2'd1;
               else begin sw_en <= 1'b0; state <= OFF; end
        OFF:   if (!BUG && wake_req) begin sw_en <= 1'b1; state <= ON; end  // abort: back up at once
               else state <= SLEEP;
        SLEEP: if (wake_req) begin sw_en <= 1'b1; state <= ON; end
        ON:    if (pwr_ack) begin pd_rst_n <= 1'b0; state <= RST; end
        RST:   begin pd_rst_n <= 1'b1; state <= REL; end
        REL:   begin iso_en <= 1'b0; state <= RUN; end
        default: state <= RUN;
      endcase
    end
endmodule

module power_switch (input wire clk, input wire sw_en, output wire pwr_ack);
  reg [2:0] chain = 3'b111;
  always @(posedge clk or negedge sw_en)
    if (!sw_en) chain <= 3'b000;
    else        chain <= {chain[1:0], 1'b1};
  assign pwr_ack = chain[2];
endmodule

module pd_sw (input wire clk, input wire vdd_on, input wire rst_n, output wire [7:0] data);
  reg [7:0] cnt;
  always @(posedge clk or negedge vdd_on or negedge rst_n)
    if (!vdd_on)     cnt <= 8'hxx;
    else if (!rst_n) cnt <= 8'd0;
    else             cnt <= cnt + 8'd1;
  assign data = vdd_on ? cnt : 8'hxx;
endmodule

module cov_lab #(parameter BUG = 1) (
  input  wire        clk, rst_n, sleep_req, wake_req,
  output wire        iso_en, sw_en, pwr_ack, pd_rst_n,
  output wire [2:0]  state,
  output wire [7:0]  data_iso
);
  wire [7:0] data_raw;
  pmu_cov #(.BUG(BUG)) u_pmu (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .pwr_ack(pwr_ack), .iso_en(iso_en), .sw_en(sw_en), .pd_rst_n(pd_rst_n), .state(state));
  power_switch u_sw (.clk(clk), .sw_en(sw_en), .pwr_ack(pwr_ack));
  pd_sw u_pd (.clk(clk), .vdd_on(pwr_ack), .rst_n(rst_n & pd_rst_n), .data(data_raw));
  assign data_iso = iso_en ? 8'h00 : data_raw;
endmodule
