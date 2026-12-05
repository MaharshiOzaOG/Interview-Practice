// ============================================================
// Example 2 : Power gating, emulated in plain SystemVerilog
//   - pd_core        : the switchable (power-gated) domain
//   - ret_shadow      : always-on retention storage ("balloon latch")
//   - iso_cell        : isolation clamp on domain outputs
//   - pwr_switch_chain: daisy-chained header switches (limits in-rush)
//   - pmu_fsm         : always-on power controller (the sequencer)
//   - pg_top          : ties it all together
// No UPF needed: we model "supply off" by corrupting state to X,
// which is exactly what a power-aware simulator does for you.
//
// Try a bug: add  +define+BUG_EARLY_ISO_RELEASE  (compile options)
//         or      +define+BUG_NO_RESTORE         (retention never restored)
// ============================================================

// ---------------- Latch-based ICG (same as Example 1) ----------------
module icg_cell (input logic clk, en, test_en, output logic gclk);
  logic en_l;
  always_latch if (!clk) en_l = en | test_en;
  assign gclk = clk & en_l;
endmodule

// ---------------- Isolation cell ----------------
// iso_en = 1 -> output clamped to CLAMP, regardless of (possibly X) input
module iso_cell #(parameter bit CLAMP = 1'b0) (
  input  logic in, iso_en,
  output logic out
);
  assign out = iso_en ? CLAMP : in;
endmodule

// ---------------- Power switch chain ----------------
// N segments turn on one after another (staggered) to limit in-rush
// current. ack rises only when the LAST segment is on = domain is stable.
module pwr_switch_chain #(parameter int N_SEG = 4) (
  input  logic clk, rst_n,     // always-on clock/reset
  input  logic sw_en,          // request from PMU
  output logic vdd_on,         // domain supply is good
  output logic sw_ack          // handshake back to PMU
);
  logic [N_SEG-1:0] seg;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)      seg <= '0;
    else if (sw_en)  seg <= {seg[N_SEG-2:0], 1'b1};  // one more segment per cycle
    else             seg <= '0;                      // turn-off is instant
  end
  assign vdd_on = seg[N_SEG-1];
  assign sw_ack = seg[N_SEG-1];
endmodule

// ---------------- Retention storage (always-on) ----------------
module ret_shadow #(parameter int W = 8) (
  input  logic         save,          // pulse: copy main flop -> shadow
  input  logic [W-1:0] d_main,
  output logic [W-1:0] q_shadow
);
  always @(posedge save) q_shadow <= d_main;
endmodule

// ---------------- The switchable domain ----------------
// ctx : RETAINED register (survives power-off via ret_shadow)
// acc : NON-retained accumulator (comes back as reset value)
module pd_core (
  input  logic       vdd_on,      // emulated supply
  input  logic       gclk,        // gated clock
  input  logic       rst_n,       // domain reset (from PMU)
  input  logic       restore,     // retention restore
  input  logic [7:0] shadow_q,    // from always-on shadow
  input  logic       wr_ctx,
  input  logic       wr_acc,
  input  logic [7:0] wdata,
  output logic [7:0] ctx,
  output logic [7:0] acc,
  output logic [7:0] dout,
  output logic       dvalid
);
  // NOTE on sensitivity lists: "posedge vdd_on" models the fact that a real
  // async reset is LEVEL sensitive - if reset is held low while power ramps up,
  // the flop comes out of power-up already in reset. Without it, the flop
  // would stay X (a classic power-aware simulation finding!).

  // Retained flop: power-off -> X, restore has priority over reset
  always @(posedge gclk or negedge rst_n or posedge restore
           or negedge vdd_on or posedge vdd_on) begin
    if (!vdd_on)       ctx <= 'x;           // supply gone: state lost
    else if (restore)  ctx <= shadow_q;     // balloon latch -> main flop
    else if (!rst_n)   ctx <= '0;
    else if (wr_ctx)   ctx <= wdata;
  end

  // Non-retained flop
  always @(posedge gclk or negedge rst_n or negedge vdd_on or posedge vdd_on) begin
    if (!vdd_on)       acc <= 'x;
    else if (!rst_n)   acc <= '0;
    else if (wr_acc)   acc <= acc + wdata;
  end

  // Outputs: combinational, so they go X when the domain is off
  assign dout   = vdd_on ? (ctx ^ acc) : 'x;
  assign dvalid = vdd_on ? 1'b1        : 1'bx;
endmodule

// ---------------- Power Management Unit (always-on) ----------------
// State type lives in a package so the testbench (and UVM env) can use it
package pmu_pkg;
  typedef enum logic [3:0] {
    S_ON, S_CLK_OFF, S_ISO_ON, S_SAVE, S_RST_ON, S_SW_OFF, S_OFF,
    S_SW_ON, S_RESTORE, S_RST_OFF, S_ISO_OFF, S_CLK_ON
  } pmu_state_e;
endpackage

module pmu_fsm import pmu_pkg::*; (
  input  logic       clk, rst_n,          // always-on
  input  logic       pwr_down_req,
  input  logic       pwr_up_req,
  input  logic       sw_ack,
  output logic       clk_en,
  output logic       iso_en,
  output logic       save,
  output logic       restore,
  output logic       dom_rst_n,
  output logic       sw_en,
  output pmu_state_e state
);
  pmu_state_e nxt;
  logic       ret_valid;   // 1 = shadow holds a real saved context (warm boot)

  // ---- next state ----
  always_comb begin
    nxt = state;
    unique case (state)
      // ----- power-DOWN sequence -----
      S_ON      : if (pwr_down_req) nxt = S_CLK_OFF;
      S_CLK_OFF :                   nxt = S_ISO_ON;   // 1. stop the clock
      S_ISO_ON  :                   nxt = S_SAVE;     // 2. clamp outputs
      S_SAVE    :                   nxt = S_RST_ON;   // 3. save retained state
      S_RST_ON  :                   nxt = S_SW_OFF;   // 4. assert domain reset
      S_SW_OFF  : if (!sw_ack)      nxt = S_OFF;      // 5. switch off, wait
      S_OFF     : if (pwr_up_req)   nxt = S_SW_ON;
      // ----- power-UP sequence -----
      S_SW_ON   : if (sw_ack) begin                   // 1. power on, wait stable
`ifdef BUG_NO_RESTORE
                    if (0)         nxt = S_RESTORE;   //    BUG: restore skipped
`else
                    if (ret_valid) nxt = S_RESTORE;   //    warm boot
`endif
                    else           nxt = S_RST_OFF;   //    cold boot: nothing to restore
                  end
      S_RESTORE :                   nxt = S_RST_OFF;  // 2. restore retained state
`ifdef BUG_EARLY_ISO_RELEASE
      S_RST_OFF :                   nxt = S_CLK_ON;   // BUG: skips ISO_OFF ordering
      S_CLK_ON  :                   nxt = S_ISO_OFF;
      S_ISO_OFF :                   nxt = S_ON;
`else
      S_RST_OFF :                   nxt = S_ISO_OFF;  // 3. release reset
      S_ISO_OFF :                   nxt = S_CLK_ON;   // 4. release isolation
      S_CLK_ON  :                   nxt = S_ON;       // 5. restart the clock
`endif
      default   :                   nxt = S_ON;
    endcase
  end

  // Chip reset = COLD BOOT: the domain starts OFF and runs the power-up
  // half of the sequence (isolated, clock off, reset held, switch on).
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) state <= S_SW_ON;
    else        state <= nxt;

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)              ret_valid <= 0;
    else if (nxt == S_SAVE)  ret_valid <= 1;

  // ---- registered (glitch-free) outputs ----
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      clk_en <= 0; iso_en <= 1; save <= 0; restore <= 0;   // safe reset values
      dom_rst_n <= 0; sw_en <= 1;
    end else begin
      save    <= (nxt == S_SAVE);
      restore <= (nxt == S_RESTORE);
      case (nxt)
        S_CLK_OFF : clk_en    <= 0;
        S_ISO_ON  : iso_en    <= 1;
        S_RST_ON  : dom_rst_n <= 0;
        S_SW_OFF  : sw_en     <= 0;
        S_SW_ON   : sw_en     <= 1;
        S_RST_OFF : dom_rst_n <= 1;
        S_ISO_OFF : iso_en    <= 0;
        S_CLK_ON  : clk_en    <= 1;
        default   : ;
      endcase
    end
  end
endmodule

// ---------------- Top ----------------
module pg_top import pmu_pkg::*; (
  input  logic       clk, rst_n,          // always-on
  input  logic       pwr_down_req, pwr_up_req,
  input  logic       wr_ctx, wr_acc,
  input  logic [7:0] wdata,
  output logic [7:0] dout_iso,            // what the always-on world sees
  output logic       dvalid_iso,
  output pmu_state_e pmu_state
);
  logic clk_en, iso_en, save, restore, dom_rst_n, sw_en, sw_ack, vdd_on, gclk;
  logic [7:0] ctx, acc, dout, shadow_q;
  logic       dvalid;

  pmu_fsm u_pmu (.clk, .rst_n, .pwr_down_req, .pwr_up_req, .sw_ack,
                 .clk_en, .iso_en, .save, .restore, .dom_rst_n, .sw_en,
                 .state(pmu_state));

  pwr_switch_chain #(.N_SEG(4)) u_sw (.clk, .rst_n, .sw_en, .vdd_on, .sw_ack);

  icg_cell u_icg (.clk, .en(clk_en), .test_en(1'b0), .gclk);

  ret_shadow #(.W(8)) u_ret (.save, .d_main(ctx), .q_shadow(shadow_q));

  pd_core u_core (.vdd_on, .gclk, .rst_n(dom_rst_n), .restore, .shadow_q,
                  .wr_ctx, .wr_acc, .wdata, .ctx, .acc, .dout, .dvalid);

  // Isolation on every domain output (data clamps 0, valid clamps 0)
  for (genvar i = 0; i < 8; i++) begin : g_iso
    iso_cell #(.CLAMP(1'b0)) u_iso (.in(dout[i]), .iso_en, .out(dout_iso[i]));
  end
  iso_cell #(.CLAMP(1'b0)) u_iso_v (.in(dvalid), .iso_en, .out(dvalid_iso));
endmodule
