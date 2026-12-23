`timescale 1ns/1ps
// Lab 16 - The low power parts behind the UPF practice cases.
// Pairs with upf-coding-practice.html. Paste this file on the design side of
// EDA Playground and testbench.sv on the other side. Icarus Verilog is enough.
//
// The simulator here does not read UPF. Each module below behaves like the
// cell that one UPF command would create, so the waveform shows what a
// power-aware simulator would show. The comment names that command.
//
//   rail       create_power_switch    a supply that ramps, with an acknowledge
//   iso_cell   set_isolation          clamps a wire while the sender is off
//   ls_wire    set_level_shifter      a wire between two voltages
//   core_m     set_retention          a core: some state kept, some lost
//   icg        (RTL, not UPF)         the clock gate
//   psm_core   (RTL, not UPF)         the power state machine of one core
//   clk_mux_*  (RTL, not UPF)         clock switching

// A switched supply in millivolts. ack = 1 when the last switch cell sees a
// full rail. ack = 0 when the rail is empty. In between, ack keeps its old value.
module rail #(parameter FULL = 800, UP = 200, DN = 200, INIT = 1) (
  input  wire clk, on,
  output integer mv,
  output reg  ack
);
  initial begin mv = INIT ? FULL : 0; ack = INIT; end
  always @(posedge clk) begin
    if (on)  mv <= (mv + UP > FULL) ? FULL : mv + UP;
    else     mv <= (mv - DN < 0)    ? 0    : mv - DN;
  end
  always @(mv) if (mv == FULL) ack <= 1'b1; else if (mv == 0) ack <= 1'b0;
endmodule

// Isolation cell on an always-on supply.
module iso_cell #(parameter CLAMP = 0) (input wire d, en, output wire q);
  assign q = en ? CLAMP[0] : d;
endmodule

// A wire from a sender at tx_mv to a receiver at rx_mv. Without a shifter, a 1
// that is more than 150 mV too low is neither 0 nor 1 for the receiver.
// (This check is part of the lab. In a real flow the static checker finds it.)
module ls_wire (input wire d, shifter, input integer tx_mv, rx_mv, output wire q);
  assign q = (!shifter && d === 1'b1 && tx_mv < rx_mv - 150) ? 1'bx : d;
endmodule

// Clock gate: a latch that is open while clk is low, then an AND.
module icg (input wire clk, en, output wire gclk);
  reg q;
  initial q = 1'b1;
  always @(clk or en) if (!clk) q = en;
  assign gclk = clk & q;
endmodule

// One core. Everything is X while the supply is not ok.
//   hist : branch history, retained (keep is the always-on retention latch)
//   req  : a request to the L2, not retained, cleared by the core reset
module core_m (
  input  wire gclk, rst_n, ok, save, restore, work,
  output reg  req,
  output reg  [7:0] hist,
  output reg  [7:0] keep
);
  reg [1:0] n;
  initial begin hist = 8'h26; keep = 8'h00; req = 1'b0; n = 2'd0; end
  always @(posedge save) keep <= ok ? hist : 8'hxx;
  always @(posedge gclk or negedge ok or posedge restore)
    if (!ok)          hist <= 8'hxx;
    else if (restore) hist <= keep;
    else if (work)    hist <= hist + 8'd1;
  always @(posedge gclk or negedge rst_n or negedge ok or posedge ok)
    if (!ok)          begin req <= 1'bx; n <= 2'bxx; end
    else if (!rst_n)  begin req <= 1'b0; n <= 2'd0;  end
    else              begin n <= n + 2'd1; req <= work && (n == 2'd1); end
endmodule

// The power state machine of one core.
// Down: clock off, isolate, save, reset on, switch off, wait for ack = 0.
// Up  : switch on, wait for ack = 1, restore, clock on, reset off, release.
// The parameters put a bug in:
//   ISO_LATE   isolation comes after the switch
//   NO_ACK     power-up does not wait for the acknowledge
//   TURN_BACK  a wake-up turns the switch round before the power-down is finished
module psm_core #(parameter ISO_LATE = 0, NO_ACK = 0, TURN_BACK = 0) (
  input  wire clk, sleep, ack,
  output reg  clk_en, iso, save, restore, rst_n, sw,
  output reg  [3:0] st
);
  localparam RUN = 0, ISO = 1, SAVE = 2, RST = 3, SWOFF = 4, OFF = 5,
             SWON = 6, REST = 7, CLKON = 8, RSTOFF = 9, REL = 10;
  initial begin clk_en = 1; iso = 0; save = 0; restore = 0; rst_n = 1; sw = 1; st = RUN; end
  always @(posedge clk) begin
    save <= 1'b0; restore <= 1'b0;
    case (st)
      RUN:    if (sleep) begin clk_en <= 1'b0; st <= ISO; end
      ISO:    begin if (!ISO_LATE) iso <= 1'b1; st <= SAVE; end
      SAVE:   begin save  <= 1'b1; st <= RST; end
      RST:    begin rst_n <= 1'b0; st <= SWOFF; end
      SWOFF:  begin sw <= 1'b0; st <= OFF; end
      OFF:    begin
                if (ISO_LATE && !ack) iso <= 1'b1;
                if (!sleep && (TURN_BACK || !ack)) begin sw <= 1'b1; st <= SWON; end
              end
      SWON:   if (ack || NO_ACK) begin restore <= 1'b1; st <= REST; end
      REST:   st <= CLKON;
      CLKON:  begin clk_en <= 1'b1; st <= RSTOFF; end
      RSTOFF: begin rst_n  <= 1'b1; st <= REL; end
      REL:    begin iso    <= 1'b0; st <= RUN; end
      default: st <= RUN;
    endcase
  end
endmodule

// The plain mux: correct as logic, wrong as a clock.
module clk_mux_plain (input wire clk_a, clk_b, sel_a, output wire y);
  assign y = sel_a ? clk_a : clk_b;
endmodule

// Glitch-free mux. A gate turns on only when it is selected AND the other gate is
// already off. SYNC = 1 adds two flops per side for clocks from two PLLs.
module clk_mux_gf #(parameter SYNC = 0) (
  input  wire clk_a, clk_b, sel_a,
  output reg  en_a, en_b,
  output wire y
);
  reg a1, a2, b1, b2;
  initial begin en_a = 1'b0; en_b = 1'b1; a1 = 0; a2 = 0; b1 = 1; b2 = 1; end
  wire a_ask =  sel_a & ~en_b;
  wire b_ask = ~sel_a & ~en_a;
  always @(posedge clk_a) begin a1 <= a_ask; a2 <= a1; end
  always @(posedge clk_b) begin b1 <= b_ask; b2 <= b1; end
  always @(negedge clk_a) en_a <= SYNC ? a2 : a_ask;
  always @(negedge clk_b) en_b <= SYNC ? b2 : b_ask;
  assign y = (clk_a & en_a) | (clk_b & en_b);
endmodule
