// ============================================================
// Example 4 testbench : throttling loops
// ============================================================
module tb;
  logic clk = 0, rst_n = 0;
  logic [1:0] n_alu = 0;
  logic lsu_op = 0, fpu_op = 0, droop = 0;
  logic [7:0] temp_c = 50;
  logic core_clk_en;
  logic [2:0] level;
  logic [15:0] energy;
  int errors = 0;

  always #5 clk = ~clk;

  throttle_top dut (.*);

  // ---------------- Assertions ----------------
  // T1: level moves at most one step per window (unless thermal emergency)
  a_one_step: assert property (@(posedge clk) disable iff (!rst_n)
      (temp_c < 105) |=> ((level == $past(level)) ||
                          (level == $past(level) + 1) ||
                          (level == $past(level) - 1)))
    else $error("T1: level jumped by more than one step");

  // T2: droop must kill the clock enable in the SAME cycle
  a_droop_fast: assert property (@(posedge clk) disable iff (!rst_n)
      droop |-> !core_clk_en)
    else $error("T2: clock enabled during droop");

  // T3: thermal emergency -> max throttle on the next cycle
  a_thermal: assert property (@(posedge clk) disable iff (!rst_n)
      (temp_c >= 105) |=> (level == 3'd7))
    else $error("T3: no emergency throttle");

  // T4: at level 0 (and no droop) the clock is never skipped
  a_no_skip_l0: assert property (@(posedge clk) disable iff (!rst_n)
      (level == 0 && !dut.droop_block) |-> core_clk_en)
    else $error("T4: skipped a cycle at level 0");

  // T5 (scoreboard style): enabled cycles in each 8-cycle span == 8 - level
  int en_cnt, span;
  logic [2:0] lvl_at_start;
  always @(posedge clk) begin
    if (!rst_n || dut.droop_block) begin span = 0; en_cnt = 0; end
    else begin
      if (span == 0) lvl_at_start = level;
      if (level != lvl_at_start) begin span = 0; en_cnt = 0; lvl_at_start = level; end
      en_cnt += core_clk_en;
      span++;
      if (span == 8) begin
        if (en_cnt != 8 - lvl_at_start) begin
          errors++;
          $error("T5: level %0d gave %0d/8 enabled cycles", lvl_at_start, en_cnt);
        end
        span = 0; en_cnt = 0;
      end
    end
  end

  // ---------------- Stimulus ----------------
  // The core only does work in cycles where it actually gets a clock,
  // so throttling REDUCES the measured energy -> a real closed loop.
  task automatic run(input int cycles, input int intensity);
    repeat (cycles) begin
      @(negedge clk);
      n_alu  = !core_clk_en   ? 2'd0 :
               (intensity >= 1) ? 2'd3 : 2'($urandom_range(0,1));
      lsu_op = core_clk_en && (intensity >= 2);
      fpu_op = core_clk_en && (intensity >= 3);
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    repeat (2) @(negedge clk); rst_n = 1;

    $display("-- light load");     run(200, 0);  $display("   level=%0d energy=%0d", level, energy);
    $display("-- power virus");    run(400, 3);  $display("   level=%0d energy=%0d", level, energy);
    $display("-- back to light");  run(400, 0);  $display("   level=%0d energy=%0d", level, energy);

    $display("-- voltage droop event");
    @(negedge clk) droop = 1;
    @(negedge clk) droop = 0;
    run(20, 0);

    $display("-- thermal emergency");
    @(negedge clk) temp_c = 110;
    run(5, 0);    $display("   level=%0d", level);
    @(negedge clk) temp_c = 60;
    run(300, 0);  $display("   level=%0d after cool-down", level);

    $display("==============================================");
    if (errors == 0) $display(" TEST PASSED (check assertion messages too)");
    else             $display(" TEST FAILED: %0d errors", errors);
    $display("==============================================");
    $finish;
  end
endmodule
