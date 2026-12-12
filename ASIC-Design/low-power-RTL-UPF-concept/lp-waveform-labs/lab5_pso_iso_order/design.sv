`timescale 1ns/1ps
// Lab 5 - Power shut-off sequence: isolation order
// Lecture link: 3-2 (isolation: a powered-off output floats -> X in simulation,
// short-circuit current in silicon), 5 (PSO challenges: "functionally verify
// power up/down sequences", "ensure shut-off logic does not propagate bad
// signals").
//
// PD_SW  : switchable domain, an 8-bit counter. Its output goes to PD_AON.
// PD_AON : always-on accumulator acc <= acc + data_iso, and the PMU.
// Isolation cell on the crossing clamps to 0 when iso_en = 1.
// BUG = 1 : PMU switches power off BEFORE isolating, and on wake-up releases
//           isolation as soon as it turns the switch on (before power-good
//           and before the domain reset).
// BUG = 0 : iso_en -> switch off ... switch on -> wait ack -> reset -> release.

module pmu #(parameter BUG = 1) (
  input  wire clk, rst_n,
  input  wire sleep_req, wake_req, pwr_ack,
  output reg  iso_en, sw_en, pd_rst_n,
  output reg  [2:0] state
);
  localparam RUN = 3'd0, ISO = 3'd1, OFF = 3'd2, SLEEP = 3'd3,
             ON = 3'd4, RST = 3'd5, REL = 3'd6;
  reg [1:0] wait_cnt;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      state <= RUN; iso_en <= 1'b0; sw_en <= 1'b1; pd_rst_n <= 1'b1; wait_cnt <= 2'd0;
    end else begin
      case (state)
        RUN:   if (sleep_req) begin
                 if (BUG) begin sw_en <= 1'b0; state <= ISO; wait_cnt <= 2'd2; end   // power first (wrong)
                 else     begin iso_en <= 1'b1; state <= OFF; end                    // isolate first
               end
        ISO:   if (wait_cnt != 0) wait_cnt <= wait_cnt - 2'd1;                        // BUG path only
               else begin iso_en <= 1'b1; state <= SLEEP; end
        OFF:   begin sw_en <= 1'b0; state <= SLEEP; end
        SLEEP: if (wake_req) begin
                 sw_en <= 1'b1;
                 if (BUG) begin iso_en <= 1'b0; state <= RUN; end                     // release at once (wrong)
                 else     state <= ON;
               end
        ON:    if (pwr_ack) begin pd_rst_n <= 1'b0; state <= RST; end                 // wait for power-good
        RST:   begin pd_rst_n <= 1'b1; state <= REL; end
        REL:   begin iso_en <= 1'b0; state <= RUN; end
        default: state <= RUN;
      endcase
    end
endmodule

// Power switch: power-good (ack) 3 cycles after the enable; off at once.
module power_switch (input wire clk, input wire sw_en, output wire pwr_ack);
  reg [2:0] chain = 3'b111;
  always @(posedge clk or negedge sw_en)
    if (!sw_en) chain <= 3'b000;
    else        chain <= {chain[1:0], 1'b1};
  assign pwr_ack = chain[2];
endmodule

// Switchable domain: forgets everything (X) when its supply is off.
module pd_sw (input wire clk, input wire vdd_on, input wire rst_n, output wire [7:0] data);
  reg [7:0] cnt;
  always @(posedge clk or negedge vdd_on or negedge rst_n)
    if (!vdd_on)     cnt <= 8'hxx;       // supply gone: state lost
    else if (!rst_n) cnt <= 8'd0;
    else             cnt <= cnt + 8'd1;
  assign data = vdd_on ? cnt : 8'hxx;     // an unpowered output floats
endmodule

module pso_lab #(parameter BUG = 1) (
  input  wire       clk, rst_n, sleep_req, wake_req,
  output wire       iso_en, sw_en, pwr_ack, pd_rst_n,
  output wire [2:0] state,
  output wire [7:0] data_raw, data_iso,
  output reg  [11:0] acc
);
  pmu #(.BUG(BUG)) u_pmu (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .pwr_ack(pwr_ack), .iso_en(iso_en), .sw_en(sw_en), .pd_rst_n(pd_rst_n), .state(state));
  power_switch u_sw (.clk(clk), .sw_en(sw_en), .pwr_ack(pwr_ack));
  pd_sw u_pd (.clk(clk), .vdd_on(pwr_ack), .rst_n(rst_n & pd_rst_n), .data(data_raw));

  assign data_iso = iso_en ? 8'h00 : data_raw;     // AND-type isolation, clamp 0

  always @(posedge clk or negedge rst_n)           // always-on consumer
    if (!rst_n) acc <= 12'd0;
    else        acc <= acc + {4'd0, data_iso};
endmodule
