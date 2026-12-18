`timescale 1ns/1ps
// Lab 13 - Simstates: what the simulator does to a domain at a low voltage
// Guide link: course guide §17.4 (simstates), RTL/UPF guide §9.
//
// PD_CPU has three supply states, written in the UPF with a simstate each:
//   add_power_state PD_CPU.primary -supply \
//     -state {ON  -supply_expr {power == `{FULL_ON, 1.0}} -simstate NORMAL} \
//     -state {RET -supply_expr {power == `{FULL_ON, 0.6}} -simstate <SIM> } \
//     -state {OFF -supply_expr {power == `{OFF}}          -simstate CORRUPT}
// RET (0.6 V) is a drowsy voltage: the flops can HOLD their value but cannot
// be trusted to SWITCH. The UPF author chooses which simstate models that:
//   SIM = 0 : CORRUPT_STATE_ON_CHANGE  a register that would change goes X
//   SIM = 1 : CORRUPT_ON_ACTIVITY      any activity on the domain's inputs
//                                      (here the clock) corrupts every register
//   SIM = 2 : NORMAL                   the author was optimistic: nothing is corrupted
// This RTL model applies the chosen simstate by hand, the way a power-aware
// simulator would apply it from the UPF.
//
// The DVFS controller drops the voltage to RET and later brings it back.
// BUG = 1 : the voltage drops while the clock still runs (clock stopped too late)
// BUG = 0 : clock stopped first; on the way up, the clock restarts only after
//           the regulator reports the voltage is back (v_ok)

module cpu_domain #(parameter SIM = 0) (
  input  wire       clk, rst_n,
  input  wire [1:0] vstate,          // 2 = ON, 1 = RET, 0 = OFF  (from the supply model)
  input  wire       cfg_we,
  input  wire [7:0] cfg_d,
  output reg  [7:0] cnt,             // changes every clock
  output reg  [7:0] cfg              // changes only when written
);
  localparam ON = 2'd2, RET = 2'd1;
  wire [7:0] cnt_nx = cnt + 8'd1;
  wire [7:0] cfg_nx = cfg_we ? cfg_d : cfg;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin cnt <= 8'd0; cfg <= 8'h00; end
    else if (vstate == ON || (vstate == RET && SIM == 2)) begin
      cnt <= cnt_nx; cfg <= cfg_nx;                                    // NORMAL
    end else if (vstate == RET && SIM == 0) begin                      // CORRUPT_STATE_ON_CHANGE
      cnt <= (cnt_nx !== cnt) ? 8'hxx : cnt;
      cfg <= (cfg_nx !== cfg) ? 8'hxx : cfg;
    end else begin                                                     // CORRUPT_ON_ACTIVITY (and OFF = CORRUPT)
      cnt <= 8'hxx; cfg <= 8'hxx;
    end
endmodule

// Regulator: reaches the requested voltage 2 cycles after the request changes.
// v_ok = 1 when the supply is at the requested level.
module regulator (input wire clk, rst_n, input wire want_ret, output reg [1:0] vstate, output wire v_ok);
  reg [1:0] t;
  wire [1:0] target = want_ret ? 2'd1 : 2'd2;
  always @(posedge clk or negedge rst_n)
    if (!rst_n)                  begin vstate <= 2'd2; t <= 2'd0; end
    else if (vstate == target)   t <= 2'd0;
    else if (t == 2'd1)          begin vstate <= target; t <= 2'd0; end
    else                         t <= t + 2'd1;
  assign v_ok = (vstate == target);
endmodule

module dvfs_ctrl #(parameter BUG = 1) (
  input  wire clk, rst_n, drowsy_req, wake_req, v_ok,
  output reg  clk_en, want_ret,
  output reg  [1:0] state
);
  localparam RUN = 2'd0, DOWN = 2'd1, DROWSY = 2'd2, UP = 2'd3;
  reg [1:0] n;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin state <= RUN; clk_en <= 1'b1; want_ret <= 1'b0; n <= 2'd0; end
    else case (state)
      RUN:    if (drowsy_req) begin
                if (BUG) begin want_ret <= 1'b1; n <= 2'd3; end   // voltage first (wrong)
                else     clk_en <= 1'b0;                          // clock first
                state <= DOWN;
              end
      DOWN:   if (BUG) begin                                      // stop the clock 3 cycles later
                if (n != 0) n <= n - 2'd1;
                else begin clk_en <= 1'b0; state <= DROWSY; end
              end else begin want_ret <= 1'b1; state <= DROWSY; end
      DROWSY: if (wake_req) begin
                want_ret <= 1'b0;
                if (BUG) clk_en <= 1'b1;                          // clock on with the voltage still low
                state <= UP;
              end
      UP:     if (v_ok) begin clk_en <= 1'b1; state <= RUN; end   // wait until the voltage is back
      default: state <= RUN;
    endcase
endmodule

module simstate_lab #(parameter BUG = 1, parameter SIM = 0) (
  input  wire       clk, rst_n, drowsy_req, wake_req, cfg_we,
  input  wire [7:0] cfg_d,
  output wire       gclk, clk_en, want_ret, v_ok,
  output wire [1:0] vstate, state,
  output wire [7:0] cnt, cfg
);
  dvfs_ctrl #(.BUG(BUG)) u_ctl (.clk(clk), .rst_n(rst_n), .drowsy_req(drowsy_req), .wake_req(wake_req),
    .v_ok(v_ok), .clk_en(clk_en), .want_ret(want_ret), .state(state));
  regulator u_reg (.clk(clk), .rst_n(rst_n), .want_ret(want_ret), .vstate(vstate), .v_ok(v_ok));
  reg en_lat;                                              // latch-based clock gate
  always @(clk or clk_en) if (!clk) en_lat = clk_en;
  assign gclk = clk & en_lat;
  cpu_domain #(.SIM(SIM)) u_cpu (.clk(gclk), .rst_n(rst_n), .vstate(vstate), .cfg_we(cfg_we), .cfg_d(cfg_d),
    .cnt(cnt), .cfg(cfg));
endmodule
