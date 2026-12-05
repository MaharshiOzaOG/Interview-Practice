// ============================================================
// Example 4 : Power / thermal / droop throttling
//   - power_meter   : digital power meter (weighted activity counters)
//   - throttle_ctrl : closed-loop controller with hysteresis +
//                     thermal emergency + fast droop response
//   - clock_skipper : turns a throttle level (0..7) into an evenly
//                     spread clock-enable pattern (drives an ICG)
// ============================================================

// ---------------- Digital power meter ----------------
// Every cycle the core reports what it did. Each event has a weight
// (≈ energy per event, calibrated from power simulation / silicon).
// At the end of each WINDOW we publish the total = average power proxy.
module power_meter #(
  parameter int WINDOW = 32,
  parameter int W_ALU = 2, W_LSU = 4, W_FPU = 6
) (
  input  logic        clk, rst_n,
  input  logic [1:0]  n_alu,        // # ALU ops this cycle (0..3)
  input  logic        lsu_op,
  input  logic        fpu_op,
  output logic [15:0] energy,       // last window's total
  output logic        energy_vld    // 1-cycle pulse per window
);
  logic [15:0] acc;
  int          cnt;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin acc <= 0; cnt <= 0; energy <= 0; energy_vld <= 0; end
    else begin
      energy_vld <= 0;
      if (cnt == WINDOW - 1) begin
        energy     <= acc + n_alu*W_ALU + lsu_op*W_LSU + fpu_op*W_FPU;
        energy_vld <= 1;
        acc        <= 0;
        cnt        <= 0;
      end else begin
        acc <= acc + n_alu*W_ALU + lsu_op*W_LSU + fpu_op*W_FPU;
        cnt <= cnt + 1;
      end
    end
  end
endmodule

// ---------------- Throttle controller ----------------
module throttle_ctrl #(
  parameter int HI_TH   = 300,  // above this: throttle harder
  parameter int LO_TH   = 200,  // below this: relax   (gap = hysteresis)
  parameter int T_CRIT  = 105,  // deg C : thermal emergency
  parameter int DROOP_HOLD = 4  // cycles to keep skipping after a droop
) (
  input  logic        clk, rst_n,
  input  logic [15:0] energy,
  input  logic        energy_vld,
  input  logic [7:0]  temp_c,       // from thermal sensor (TSENS-like)
  input  logic        droop,        // from voltage-droop detector (async-ish, fast)
  output logic [2:0]  level,        // 0 = full speed ... 7 = 1/8 speed
  output logic        droop_block   // force clock off now
);
  int hold;

  // Slow loop: power + thermal, one decision per window
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) level <= 0;
    else if (temp_c >= T_CRIT)                 level <= 3'd7;       // emergency
    else if (energy_vld) begin
      if      (energy > HI_TH && level != 7)   level <= level + 1;  // one step
      else if (energy < LO_TH && level != 0)   level <= level - 1;
    end
  end

  // Fast loop: droop -> block the clock immediately for a few cycles
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)      hold <= 0;
    else if (droop)  hold <= DROOP_HOLD;
    else if (hold>0) hold <= hold - 1;
  end
  assign droop_block = droop | (hold > 0);
endmodule

// ---------------- Clock skipper ----------------
// Level L -> skip L out of every 8 cycles, spread evenly
// (accumulator / sigma-delta style, avoids bursts that cause di/dt).
module clock_skipper (
  input  logic       clk, rst_n,
  input  logic [2:0] level,
  input  logic       droop_block,
  output logic       clk_en          // goes to ICG enable
);
  logic [3:0] acc;                   // fraction accumulator, 8 = one cycle
  logic [3:0] sum;
  logic       allow;
  assign sum   = acc + (4'd8 - {1'b0, level});   // "run" credit per cycle
  assign allow = (sum >= 4'd8);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) acc <= 0;
    else        acc <= allow ? sum - 4'd8 : sum;
  end
  assign clk_en = allow & ~droop_block;
endmodule

// ---------------- Top ----------------
module throttle_top (
  input  logic        clk, rst_n,
  input  logic [1:0]  n_alu,
  input  logic        lsu_op, fpu_op,
  input  logic [7:0]  temp_c,
  input  logic        droop,
  output logic        core_clk_en,
  output logic [2:0]  level,
  output logic [15:0] energy
);
  logic energy_vld, droop_block;
  power_meter   u_pm (.clk, .rst_n, .n_alu, .lsu_op, .fpu_op, .energy, .energy_vld);
  throttle_ctrl u_tc (.clk, .rst_n, .energy, .energy_vld, .temp_c, .droop,
                      .level, .droop_block);
  clock_skipper u_cs (.clk, .rst_n, .level, .droop_block, .clk_en(core_clk_en));
endmodule
