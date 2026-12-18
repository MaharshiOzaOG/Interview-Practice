`timescale 1ns/1ps
// Lab 11 - A hard macro: an SRAM with its own power pins and a deep-sleep pin
// Guide link: course guide §17.2 (hard macros, Liberty pg_pins, power models).
//
// The SRAM is a hard macro. Its Liberty model (not RTL) says:
//   pg_pin VDDP  : periphery supply (decoders, sense amps, I/O)   -> switched net VDD_SW
//   pg_pin VDDA  : array supply (the bit cells)                   -> always-on net VDD_AON
//   pg_pin VSS
//   pin Q   : related_power_pin VDDP      (Q is meaningless when VDDP is off)
//   pin DS  : related_power_pin VDDA      (DS must work while VDDP is off)
// Its datasheet adds two rules that no UPF strategy writes for you:
//   R1  VDDP may be removed only while DS = 1 (array clamped and isolated).
//       If VDDP drops with DS = 0, the array contents are lost.
//   R2  After DS falls, wait tWAKE = 4 clocks before the first access.
//       An access inside tWAKE returns X and a write inside tWAKE is lost.
//
// The UPF connects the macro's pins; it does not create a domain inside it:
//   connect_supply_net VDD_SW  -ports {u_ram/VDDP}
//   connect_supply_net VDD_AON -ports {u_ram/VDDA}
// or, in IEEE 1801-2015 style, applies a power model shipped with the macro
// (apply_power_model ... -supply_map). See §17.2.
//
// MODE = 0 : correct PMU: DS on -> switch off ... switch on -> ack -> DS off -> wait tWAKE -> ready
// MODE = 1 : wrong order on the way down: switch off first, DS one cycle later   (breaks R1)
// MODE = 2 : correct way down, but ready one cycle after DS falls                (breaks R2)

module sram_lp (
  input  wire       clk, vddp, vdda, ds, ce, we,
  input  wire [3:0] a,
  input  wire [7:0] d,
  output reg  [7:0] q
);
  reg [7:0] mem [0:15];
  reg [2:0] wake_cnt = 3'd0;                         // macro model: starts awake
  integer i;
  wire [7:0] mem0 = mem[0], mem1 = mem[1];          // taps so the array shows in the waveform
  // R1: the array survives a periphery power-off only if DS was already set
  always @(negedge vddp) if (!ds) for (i = 0; i < 16; i = i + 1) mem[i] <= 8'hxx;
  always @(negedge vdda)          for (i = 0; i < 16; i = i + 1) mem[i] <= 8'hxx;
  // R2: tWAKE counter, loaded when DS falls
  always @(posedge clk or posedge ds)
    if (ds)                 wake_cnt <= 3'd4;
    else if (wake_cnt != 0) wake_cnt <= wake_cnt - 3'd1;
  always @(posedge clk)
    if (!vddp || ds)        q <= 8'hxx;                 // asleep or unpowered: Q undefined
    else if (ce && wake_cnt != 0) begin                 // access inside tWAKE
      q <= 8'hxx;
      if (we) mem[a] <= 8'hxx;
    end else if (ce) begin
      if (we) mem[a] <= d;
      else    q <= mem[a];
    end
endmodule

module power_switch (input wire clk, input wire sw_en, output wire pwr_ack);
  reg [2:0] chain = 3'b111;
  always @(posedge clk or negedge sw_en)
    if (!sw_en) chain <= 3'b000;
    else        chain <= {chain[1:0], 1'b1};
  assign pwr_ack = chain[2];
endmodule

module mem_pmu #(parameter MODE = 0) (
  input  wire clk, rst_n, sleep_req, wake_req, pwr_ack,
  output reg  ds, sw_en, ready,
  output reg  [2:0] state
);
  localparam RUN = 3'd0, DOWN = 3'd1, OFF = 3'd2, UP = 3'd3, WAKE = 3'd4;
  reg [2:0] cnt;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin state <= RUN; ds <= 1'b0; sw_en <= 1'b1; ready <= 1'b1; cnt <= 3'd0; end
    else case (state)
      RUN:  if (sleep_req) begin
              ready <= 1'b0;
              if (MODE == 1) sw_en <= 1'b0;            // power first (wrong)
              else           ds    <= 1'b1;            // deep sleep first
              state <= DOWN;
            end
      DOWN: begin
              if (MODE == 1) ds    <= 1'b1;
              else           sw_en <= 1'b0;
              state <= OFF;
            end
      OFF:  if (wake_req) begin sw_en <= 1'b1; state <= UP; end
      UP:   if (pwr_ack) begin ds <= 1'b0; cnt <= (MODE == 2) ? 3'd0 : 3'd4; state <= WAKE; end
      WAKE: if (cnt != 0) cnt <= cnt - 3'd1;
            else begin ready <= 1'b1; state <= RUN; end
      default: state <= RUN;
    endcase
endmodule

module sram_lab #(parameter MODE = 0) (
  input  wire       clk, rst_n, sleep_req, wake_req, ce, we,
  input  wire [3:0] a,
  input  wire [7:0] d,
  output wire [7:0] q,
  output wire       ds, sw_en, vddp, ready,
  output wire [2:0] state
);
  mem_pmu #(.MODE(MODE)) u_pmu (.clk(clk), .rst_n(rst_n), .sleep_req(sleep_req), .wake_req(wake_req),
    .pwr_ack(vddp), .ds(ds), .sw_en(sw_en), .ready(ready), .state(state));
  power_switch u_sw (.clk(clk), .sw_en(sw_en), .pwr_ack(vddp));        // VDD_SW
  sram_lp u_ram (.clk(clk), .vddp(vddp), .vdda(1'b1), .ds(ds), .ce(ce), .we(we), .a(a), .d(d), .q(q));
endmodule
