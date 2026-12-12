`timescale 1ns/1ps
// Lab 6 - State retention: when to restore, and with which polarity
// Lecture link: 3-2 (SRPG: the slave/balloon latch stays on VRET, the rest
// is switched off), 7 (Conformal Verify: "B_reg retention control polarity is
// wrong"; LP-EC: "Set polarity error"; retention control function).
//
// MODE = 0 : correct  - iso -> save -> power off ... power on -> wait ack -> restore -> release iso
// MODE = 1 : restore pulse sent together with the switch enable, i.e. before power-good
// MODE = 2 : the PMU drives an active-LOW restore_n, the retention cell pin is active-HIGH,
//            and nobody inverted it (a polarity bug, the kind CLP flags)

// Retention register: main flop on the switchable supply, shadow (balloon)
// latch on the always-on supply.
module ret_counter (
  input  wire       clk, vdd_on, rst_n,
  input  wire       save, restore,
  output wire [7:0] q_out,
  output reg  [7:0] shadow
);
  reg [7:0] q;
  always @(posedge save or negedge rst_n)          // always-on balloon latch
    if (!rst_n) shadow <= 8'd0;
    else        shadow <= q;
  always @(posedge clk or negedge vdd_on or negedge rst_n)
    if (!vdd_on)      q <= 8'hxx;                 // main flop loses its value
    else if (!rst_n)  q <= 8'd0;
    else if (restore) q <= shadow;                 // copy back from the balloon
    else              q <= q + 8'd1;
  assign q_out = vdd_on ? q : 8'hxx;
endmodule

module power_switch (input wire clk, input wire sw_en, output wire pwr_ack);
  reg [2:0] chain = 3'b111;
  always @(posedge clk or negedge sw_en)
    if (!sw_en) chain <= 3'b000;
    else        chain <= {chain[1:0], 1'b1};
  assign pwr_ack = chain[2];
endmodule

module pmu_ret #(parameter MODE = 0) (
  input  wire clk, rst_n, sleep_req, wake_req, pwr_ack,
  output reg  iso_en, save, restore_pulse, sw_en,
  output reg  [2:0] state
);
  localparam RUN = 3'd0, SAVE = 3'd1, OFF = 3'd2, SLEEP = 3'd3, ON = 3'd4, RESTORE = 3'd5, REL = 3'd6;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      state <= RUN; iso_en <= 1'b0; save <= 1'b0; restore_pulse <= 1'b0; sw_en <= 1'b1;
    end else begin
      save <= 1'b0; restore_pulse <= 1'b0;
      case (state)
        RUN:     if (sleep_req) begin iso_en <= 1'b1; state <= SAVE; end
        SAVE:    begin save <= 1'b1; state <= OFF; end
        OFF:     begin sw_en <= 1'b0; state <= SLEEP; end
        SLEEP:   if (wake_req) begin
                   sw_en <= 1'b1;
                   if (MODE == 1) begin restore_pulse <= 1'b1; state <= REL; end   // too early
                   else           state <= ON;
                 end
        ON:      if (pwr_ack) begin restore_pulse <= 1'b1; state <= RESTORE; end
        RESTORE: state <= REL;
        REL:     if (pwr_ack) begin iso_en <= 1'b0; state <= RUN; end
        default: state <= RUN;
      endcase
    end
endmodule

module ret_lab #(parameter MODE = 0) (
  input  wire       clk, rst_n, sleep_req, wake_req,
  output wire       iso_en, save, restore, sw_en, pwr_ack,
  output wire [2:0] state,
  output wire [7:0] q_out, shadow, data_iso
);
  wire restore_pulse;
  pmu_ret #(.MODE(MODE)) u_pmu (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .pwr_ack(pwr_ack), .iso_en(iso_en), .save(save), .restore_pulse(restore_pulse), .sw_en(sw_en), .state(state));
  power_switch u_sw (.clk(clk), .sw_en(sw_en), .pwr_ack(pwr_ack));

  // MODE 2: the PMU's port is really restore_n (active low) and it is wired straight through.
  assign restore = (MODE == 2) ? ~restore_pulse : restore_pulse;

  ret_counter u_reg (.clk(clk), .vdd_on(pwr_ack), .rst_n(rst_n), .save(save), .restore(restore),
    .q_out(q_out), .shadow(shadow));
  assign data_iso = iso_en ? 8'h00 : q_out;
endmodule
