// ============================================================
// Example 2 testbench : power-down / power-up with checks
// Recommended EDA Playground tool: Aldec Riviera-PRO or Synopsys VCS
// ============================================================
module tb;
  import pmu_pkg::*;
  logic clk = 0, rst_n = 0;
  logic pwr_down_req = 0, pwr_up_req = 0;
  logic wr_ctx = 0, wr_acc = 0;
  logic [7:0] wdata = 0, dout_iso;
  logic dvalid_iso;
  pmu_state_e st;
  int errors = 0;

  always #5 clk = ~clk;

  pg_top dut (.clk, .rst_n, .pwr_down_req, .pwr_up_req, .wr_ctx, .wr_acc,
              .wdata, .dout_iso, .dvalid_iso, .pmu_state(st));

  // ==========================================================
  // Power-intent assertions (what UPF + a PA simulator check)
  // ==========================================================
  // A1: whenever the domain supply is off, isolation MUST be on
  a_iso_when_off: assert property (@(posedge clk) disable iff (!rst_n)
      !dut.vdd_on |-> dut.iso_en)
    else begin errors++; $error("A1: domain off without isolation"); end

  // A2: isolation must turn on while the clock is already stopped
  a_iso_after_clk_off: assert property (@(posedge clk) disable iff (!rst_n)
      $rose(dut.iso_en) |-> !dut.clk_en)
    else begin errors++; $error("A2: isolation enabled with clock running"); end

  // A3: save / restore only with the clock stopped
  a_save_clk_off: assert property (@(posedge clk) disable iff (!rst_n)
      (dut.save || dut.restore) |-> !dut.clk_en)
    else begin errors++; $error("A3: save/restore with clock running"); end

  // A4: restore only when supply is stable (ack received)
  a_restore_pwr_ok: assert property (@(posedge clk) disable iff (!rst_n)
      dut.restore |-> dut.sw_ack)
    else begin errors++; $error("A4: restore before power good"); end

  // A5: isolation released only after reset released and before clock restarts
  a_iso_release_order: assert property (@(posedge clk) disable iff (!rst_n)
      $fell(dut.iso_en) |-> (dut.dom_rst_n && dut.vdd_on && !dut.clk_en))
    else begin errors++; $error("A5: isolation released in wrong order"); end

  // A6: outputs seen by always-on logic are NEVER X (after chip reset)
  a_no_x_out: assert property (@(posedge clk) disable iff (!rst_n)
      !$isunknown({dout_iso, dvalid_iso}))
    else begin errors++; $error("A6: X leaked out of power domain"); end

  // ==========================================================
  // Helpers
  // ==========================================================
  task automatic write_ctx(input logic [7:0] v);
    @(negedge clk); wr_ctx = 1; wdata = v;
    @(negedge clk); wr_ctx = 0;
  endtask
  task automatic add_acc(input logic [7:0] v);
    @(negedge clk); wr_acc = 1; wdata = v;
    @(negedge clk); wr_acc = 0;
  endtask
  task automatic power_down();
    @(negedge clk) pwr_down_req = 1;
    @(negedge clk) pwr_down_req = 0;
    wait (st == S_OFF);
    $display("[%0t] domain OFF   (ctx=%h acc=%h  dout_iso=%h valid=%b)",
             $time, dut.ctx, dut.acc, dout_iso, dvalid_iso);
  endtask
  task automatic power_up();
    @(negedge clk) pwr_up_req = 1;
    @(negedge clk) pwr_up_req = 0;
    wait (st == S_ON);
    @(negedge clk);
    $display("[%0t] domain ON    (ctx=%h acc=%h  dout_iso=%h valid=%b)",
             $time, dut.ctx, dut.acc, dout_iso, dvalid_iso);
  endtask
  task automatic check(input string what, input logic [7:0] got, exp);
    if (got !== exp) begin errors++; $error("%s: got %h exp %h", what, got, exp); end
    else $display("   PASS %-28s = %h", what, got);
  endtask

  // ==========================================================
  // Test
  // ==========================================================
  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb);
    repeat (2) @(negedge clk);
    rst_n = 1;
    wait (st == S_ON);              // cold boot finished

    write_ctx(8'hA5);
    add_acc(8'h10); add_acc(8'h03);
    @(negedge clk);
    check("ctx before power-down", dut.ctx, 8'hA5);
    check("acc before power-down", dut.acc, 8'h13);

    power_down();
    check("dout_iso while OFF (clamp)", dout_iso, 8'h00);
    if (!$isunknown(dut.ctx)) begin
      errors++; $error("ctx should be corrupted (X) while off");
    end else $display("   PASS ctx is X while OFF (state lost)");

    repeat (5) @(negedge clk);
    power_up();
    check("ctx after power-up (retained)", dut.ctx, 8'hA5);
    check("acc after power-up (reset)",    dut.acc, 8'h00);

    // Domain works again
    add_acc(8'h01);
    @(negedge clk);
    check("dout after resume", dout_iso, 8'hA5 ^ 8'h01);

    // Second cycle back-to-back
    write_ctx(8'h3C);
    power_down(); power_up();
    check("ctx after 2nd cycle", dut.ctx, 8'h3C);

    $display("==============================================");
    if (errors == 0) $display(" TEST PASSED");
    else             $display(" TEST FAILED: %0d errors", errors);
    $display("==============================================");
    $finish;
  end

  initial begin #20000; $fatal(1, "timeout"); end
endmodule
