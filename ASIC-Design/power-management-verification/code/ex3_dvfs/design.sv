// ============================================================
// Example 3 : DVFS / DCVS controller
//   - glitch_free_mux : switch between two ASYNC clocks with no glitch
//   - pll_model       : behavioral PLL (frequency per OPP, lock time)
//   - pmic_model      : behavioral voltage regulator (ramps, then acks)
//   - dvfs_ctrl       : the sequencer (always-on, runs on 19.2 MHz XO)
//   - dvfs_top        : ties it all together
// Golden rule checked by the testbench:
//   frequency going UP   -> raise VOLTAGE first, then frequency
//   frequency going DOWN -> lower FREQUENCY first, then voltage
// Try a bug: +define+BUG_FREQ_FIRST
// ============================================================
`timescale 1ns/1ps

// ---------------- Glitch-free clock mux ----------------
// Each side has a 2-flop synchronizer. A side can only turn ON after the
// OTHER side has confirmed it is OFF (cross-coupled feedback). The last flop
// is on the NEGATIVE edge, so the enable changes only while that clock is LOW.
module glitch_free_mux (
  input  logic clk0,     // e.g. XO (safe clock)
  input  logic clk1,     // e.g. PLL
  input  logic rst_n,
  input  logic sel,      // 0 -> clk0, 1 -> clk1   (can be async)
  output logic clk_out,
  output logic on_clk1   // status: 1 = clk1 is driving the output
);
  logic s0_a, s0_b, s1_a, s1_b;

  // side 0
  always_ff @(posedge clk0 or negedge rst_n)
    if (!rst_n) s0_a <= 1'b0; else s0_a <= ~sel & ~s1_b;
  always_ff @(negedge clk0 or negedge rst_n)
    if (!rst_n) s0_b <= 1'b0; else s0_b <= s0_a;

  // side 1
  always_ff @(posedge clk1 or negedge rst_n)
    if (!rst_n) s1_a <= 1'b0; else s1_a <=  sel & ~s0_b;
  always_ff @(negedge clk1 or negedge rst_n)
    if (!rst_n) s1_b <= 1'b0; else s1_b <= s1_a;

  assign clk_out = (clk0 & s0_b) | (clk1 & s1_b);
  assign on_clk1 = s1_b;
endmodule

// ---------------- PLL model (NOT synthesizable) ----------------
module pll_model (
  input  logic       ref_clk, rst_n,
  input  logic [1:0] fsel,        // OPP index -> frequency
  input  logic       relock,      // pulse: re-program and re-lock
  output logic       pll_clk,
  output logic       lock
);
  localparam int LOCK_CYCLES = 20;               // ref cycles to lock
  realtime half;
  logic [1:0] fsel_q;

  function automatic realtime half_period(input logic [1:0] f);
    case (f)                                     // 300/600/1000/1500 MHz
      2'd0: return 1.666;
      2'd1: return 0.833;
      2'd2: return 0.500;
      default: return 0.333;
    endcase
  endfunction

  initial pll_clk = 0;
  always begin                                   // output only when locked
    if (lock) begin
      #(half_period(fsel_q)) pll_clk = ~pll_clk;
    end else begin
      pll_clk = 0;
      @(posedge lock);
    end
  end

  int cnt;
  always_ff @(posedge ref_clk or negedge rst_n) begin
    if (!rst_n)       begin lock <= 0; cnt <= 0; fsel_q <= 0; end
    else if (relock)  begin lock <= 0; cnt <= 0; fsel_q <= fsel; end
    else if (!lock)   begin
      cnt <= cnt + 1;
      if (cnt == LOCK_CYCLES - 1) lock <= 1;
    end
  end
endmodule

// ---------------- PMIC / regulator model ----------------
module pmic_model (
  input  logic       clk, rst_n,
  input  logic       req,             // pulse with new target
  input  logic [1:0] v_target,
  output logic [1:0] v_actual,        // voltage level the rail is at NOW
  output logic       ack              // pulse when settled
);
  localparam int STEP_CYCLES = 8;     // slew rate: cycles per level
  logic [1:0] tgt;
  logic       busy;
  int         t;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin v_actual <= 0; tgt <= 0; busy <= 0; ack <= 0; t <= 0; end
    else begin
      ack <= 0;
      if (req) begin tgt <= v_target; busy <= 1; t <= 0; end
      else if (busy) begin
        if (v_actual == tgt) begin busy <= 0; ack <= 1; end
        else if (t == STEP_CYCLES - 1) begin
          t <= 0;
          v_actual <= (tgt > v_actual) ? v_actual + 1 : v_actual - 1;
        end else t <= t + 1;
      end
    end
  end
endmodule

// ---------------- DVFS controller ----------------
typedef enum logic [3:0] {
  D_IDLE, D_V_REQ, D_V_WAIT, D_TO_SAFE, D_WAIT_SAFE, D_RELOCK, D_WAIT_LOCK,
  D_TO_PLL, D_WAIT_PLL, D_DONE
} dvfs_state_e;

module dvfs_ctrl (
  input  logic       clk, rst_n,          // XO, always-on
  // request from software governor (DCVS)
  input  logic       opp_req,
  input  logic [1:0] opp_target,
  output logic       busy,
  output logic       done,
  output logic [1:0] cur_opp,
  // PMIC
  output logic       pmic_req,
  output logic [1:0] v_target,
  input  logic       pmic_ack,
  // PLL + clock mux
  output logic [1:0] pll_fsel,
  output logic       pll_relock,
  input  logic       pll_lock,
  output logic       clk_sel,             // 0 = XO, 1 = PLL
  input  logic       on_pll               // mux status (synchronized)
);
  dvfs_state_e st;
  logic [1:0]  tgt;
  logic        going_up, v_done, f_done;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st <= D_IDLE; tgt <= 0; cur_opp <= 0; going_up <= 0;
      v_done <= 0; f_done <= 0;
      pmic_req <= 0; v_target <= 0; pll_fsel <= 0; pll_relock <= 0;
      clk_sel <= 0; done <= 0;
    end else begin
      pmic_req <= 0; pll_relock <= 0; done <= 0;
      case (st)
        D_IDLE: if (opp_req && opp_target != cur_opp) begin
          tgt      <= opp_target;
          going_up <= (opp_target > cur_opp);
          v_done   <= 0; f_done <= 0;
`ifdef BUG_FREQ_FIRST
          st <= D_TO_SAFE;                          // BUG: always freq first
`else
          st <= (opp_target > cur_opp) ? D_V_REQ    // UP:   voltage first
                                       : D_TO_SAFE; // DOWN: frequency first
`endif
        end
        // ---- voltage leg ----
        D_V_REQ : begin pmic_req <= 1; v_target <= tgt; st <= D_V_WAIT; end
        D_V_WAIT: if (pmic_ack) begin
          v_done <= 1;
          st <= f_done ? D_DONE : D_TO_SAFE;
        end
        // ---- frequency leg ----
        D_TO_SAFE  : begin clk_sel <= 0; st <= D_WAIT_SAFE; end   // park on XO
        D_WAIT_SAFE: if (!on_pll) st <= D_RELOCK;
        D_RELOCK   : begin pll_fsel <= tgt; pll_relock <= 1; st <= D_WAIT_LOCK; end
        D_WAIT_LOCK: if (pll_lock && !pll_relock) st <= D_TO_PLL;
        D_TO_PLL   : begin clk_sel <= 1; st <= D_WAIT_PLL; end
        D_WAIT_PLL : if (on_pll) begin
          f_done <= 1;
          st <= v_done ? D_DONE : D_V_REQ;
        end
        D_DONE: begin cur_opp <= tgt; done <= 1; st <= D_IDLE; end
        default: st <= D_IDLE;
      endcase
    end
  end
  assign busy = (st != D_IDLE);
endmodule

// ---------------- Top ----------------
module dvfs_top (
  input  logic       xo_clk, rst_n,
  input  logic       opp_req,
  input  logic [1:0] opp_target,
  output logic       busy, done,
  output logic [1:0] cur_opp,
  output logic       core_clk,
  output logic [1:0] v_actual
);
  logic pmic_req, pmic_ack, pll_relock, pll_lock, pll_clk, clk_sel, on_pll;
  logic on_pll_s1, on_pll_s2;
  logic [1:0] v_target, pll_fsel;

  dvfs_ctrl u_ctrl (.clk(xo_clk), .rst_n, .opp_req, .opp_target, .busy, .done,
                    .cur_opp, .pmic_req, .v_target, .pmic_ack, .pll_fsel,
                    .pll_relock, .pll_lock, .clk_sel, .on_pll(on_pll_s2));

  pmic_model u_pmic (.clk(xo_clk), .rst_n, .req(pmic_req), .v_target,
                     .v_actual, .ack(pmic_ack));

  pll_model u_pll (.ref_clk(xo_clk), .rst_n, .fsel(pll_fsel), .relock(pll_relock),
                   .pll_clk, .lock(pll_lock));

  glitch_free_mux u_mux (.clk0(xo_clk), .clk1(pll_clk), .rst_n, .sel(clk_sel),
                         .clk_out(core_clk), .on_clk1(on_pll));

  // mux status crosses back into the XO domain -> 2-flop synchronizer (CDC!)
  always_ff @(posedge xo_clk or negedge rst_n)
    if (!rst_n) {on_pll_s2, on_pll_s1} <= '0;
    else        {on_pll_s2, on_pll_s1} <= {on_pll_s1, on_pll};
endmodule
