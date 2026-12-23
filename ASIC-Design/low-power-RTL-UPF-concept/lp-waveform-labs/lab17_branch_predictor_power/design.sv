`timescale 1ns/1ps
// Lab 17 - A branch predictor that sleeps. What is worth keeping?
// Pairs with the closing example of upf-coding-practice.html.
// Paste this file on the design side of EDA Playground and testbench.sv on the
// other side. Icarus Verilog is enough: the lab models the supplies in Verilog.
//
//   VDD_CORE_SW  logic, history flops and the SRAM periphery (switch SW_CORE)
//   VDD_BPA      the SRAM bit cells only                     (switch SW_BPA)
//   short sleep  SW_CORE opens, SW_BPA stays closed: the tables survive
//   long sleep   both open: the tables are lost and must be swept clean

// A switched supply in millivolts, with an acknowledge.
module rail #(parameter FULL = 800, UP = 200, DN = 200) (
  input wire clk, on, output integer mv, output reg ack);
  initial begin mv = FULL; ack = 1'b1; end
  always @(posedge clk)
    if (on) mv <= (mv + UP > FULL) ? FULL : mv + UP;
    else    mv <= (mv - DN < 0)    ? 0    : mv - DN;
  always @(mv) if (mv == FULL) ack <= 1'b1; else if (mv == 0) ack <= 1'b0;
endmodule

// 256 two-bit counters. Bit cells on VDDA, decoder and sense amps on VDDP.
// ret = 1 holds every word line low, so a dying periphery cannot disturb a cell.
module bp_table (
  input  wire       clk, we, ret,
  input  wire [7:0] ra, wa,
  input  wire [1:0] wd,
  input  wire       vdda_ok, vddp_ok,
  output wire [1:0] rd
);
  reg [1:0] mem [0:255];
  integer i;
  initial for (i = 0; i < 256; i = i + 1) mem[i] = 2'b01;
  assign rd = (vddp_ok && !ret) ? mem[ra] : 2'bxx;
  always @(posedge clk) if (we && vddp_ok && vdda_ok && !ret) mem[wa] <= wd;
  always @(negedge vdda_ok) for (i = 0; i < 256; i = i + 1) mem[i] = 2'bxx;
  always @(negedge vddp_ok) if (!ret) for (i = 0; i < 256; i = i + 1) mem[i] = 2'bxx;
endmodule

// gshare: index = history XOR branch address. Guess now, train one cycle later.
// SWEEP_ALWAYS is bug 1: reset starts the sweep even when the tables were kept.
// SWEEP_NEVER  is bug 2: nothing cleans the tables after a long sleep.
// KEEP_HIST = 0 removes the retention flops from the history register.
module bpu #(parameter KEEP_HIST = 1, SWEEP_ALWAYS = 0, SWEEP_NEVER = 0) (
  input  wire       gclk, rst_n, ok, vdda_ok, ram_ret, save, restore, kept,
  input  wire       valid, taken,            // a branch, and what it really does
  input  wire [3:0] pc,
  output wire       guess, ready,
  output reg        wrong,
  output reg  [7:0] hist
);
  reg [7:0] hist_keep, wa; reg [1:0] wd; reg we;
  reg [8:0] sweep;                           // 0 to 255 = busy, 256 = done
  wire [1:0] cnt; wire [7:0] idx = hist ^ {pc[1:0], 6'd0};
  assign ready = sweep[8];
  assign guess = ready ? cnt[1] : 1'b0;      // while sweeping: guess not taken
  bp_table u_ram (.clk(gclk), .we(we), .ret(ram_ret), .ra(idx), .wa(wa), .wd(wd),
                  .vdda_ok(vdda_ok), .vddp_ok(ok), .rd(cnt));
  initial begin hist = 0; hist_keep = 0; we = 0; wrong = 0; sweep = 9'd256; end

  always @(posedge save) hist_keep <= hist;
  always @(posedge gclk or negedge ok or posedge restore)
    if (!ok)          hist <= 8'hxx;
    else if (restore) hist <= KEEP_HIST ? hist_keep : 8'h00;
    else if (valid)   hist <= {hist[6:0], taken};

  always @(posedge gclk or negedge rst_n or negedge ok)
    if (!ok)          begin sweep <= 9'hxxx; we <= 1'bx; wrong <= 1'bx; end
    else if (!rst_n)  begin
      sweep <= ((kept && !SWEEP_ALWAYS) || SWEEP_NEVER) ? 9'd256 : 9'd0;
      we <= 1'b0; wrong <= 1'b0;
    end else if (!ready) begin               // write "weakly not taken" everywhere
      we <= 1'b1; wa <= sweep[7:0]; wd <= 2'b01; sweep <= sweep + 9'd1;
      wrong <= valid && (guess !== taken);
    end else begin
      we <= valid; wa <= idx;
      wd <= taken ? (cnt == 2'b11 ? 2'b11 : cnt + 2'b01) : (cnt == 2'b00 ? 2'b00 : cnt - 2'b01);
      wrong <= valid && (guess !== taken);
    end
endmodule

// Power state machine. drained = no branch is still waiting to train the tables.
module bp_psm (
  input  wire clk, sleep, long_sleep, drained, core_ack, bpa_ack,
  output reg  run, clk_en, ram_ret, core_iso, save, restore, rst_n, core_sw, bpa_sw, kept
);
  reg [3:0] st;                              // both rails must be empty before turning round
  initial begin run=1; clk_en=1; ram_ret=0; core_iso=0; save=0; restore=0; rst_n=1; core_sw=1; bpa_sw=1; kept=0; st=0; end
  always @(posedge clk) begin
    save <= 0; restore <= 0;
    case (st)
      0:  if (sleep) begin run <= 0; st <= 1; end          // stop fetching branches
      1:  if (drained) begin clk_en <= 0; st <= 2; end     // the last training write is done
      2:  begin core_iso <= 1; ram_ret <= 1; st <= 3; end  // clamp outputs, lock the word lines
      3:  begin save <= 1; st <= 4; end
      4:  begin rst_n <= 0; st <= 5; end
      5:  begin core_sw <= 0; bpa_sw <= !long_sleep; kept <= !long_sleep; st <= 6; end
      6:  if (!core_ack && (kept || !bpa_ack) && !sleep) begin bpa_sw <= 1; st <= 7; end
      7:  if (bpa_ack) begin core_sw <= 1; st <= 8; end    // cells first, then the periphery
      8:  if (core_ack && core_sw) begin ram_ret <= 0; restore <= 1; st <= 9; end
      9:  st <= 10;
      10: begin clk_en <= 1; st <= 11; end
      11: begin rst_n <= 1; st <= 12; end
      12: begin core_iso <= 0; run <= 1; st <= 0; end
      default: st <= 0;
    endcase
  end
endmodule
