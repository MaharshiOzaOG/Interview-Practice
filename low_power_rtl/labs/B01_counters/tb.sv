// Lab B01 testbench. You don't need to edit this file.
module tb;
  logic clk = 0, rst_n = 0;
  logic [2:0] qb, qg;
  logic [7:0] qo;

  bin_cnt    u1 (.clk, .rst_n, .q(qb));
  gray_cnt   u2 (.clk, .rst_n, .g(qg));
  onehot_cnt u3 (.clk, .rst_n, .q(qo));

  always #5 clk = ~clk;
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  // how many bits are different between two values (= how many flops toggled)
  function automatic int bits_changed(input logic [63:0] now, old);
    bits_changed = 0;
    for (int k = 0; k < 64; k++) if (now[k] !== old[k]) bits_changed++;
  endfunction

  int errors = 0, tb_sum = 0, tg_sum = 0, to_sum = 0;
  localparam int STEPS = 800;

  initial begin
    logic [2:0] qb_old, qg_old;
    logic [7:0] qo_old;
    int tb_, tg_, to_;
    @(negedge clk) rst_n = 1;
    qb_old = qb; qg_old = qg; qo_old = qo;
    $display(" step | binary | gray | one-hot  | bits changed: bin gray onehot");
    for (int s = 1; s <= STEPS; s++) begin
      @(negedge clk);
      tb_ = bits_changed(qb, qb_old);
      tg_ = bits_changed(qg, qg_old);
      to_ = bits_changed(qo, qo_old);
      if (s <= 8) $display("  %2d  |  %b   | %b  | %b |               %2d   %2d    %2d", s, qb, qg, qo, tb_, tg_, to_);
      if (s == 9) $display(" ...");
      tb_sum += tb_;  tg_sum += tg_;  to_sum += to_;
      if (qb !== 3'(s))  begin errors++; if (errors < 4) $display("  FAIL  binary should be %0d", 3'(s)); end
      if (tg_ != 1)      begin errors++; if (errors < 4) $display("  FAIL  gray changed %0d bits (must be 1)", tg_); end
      if (qo !== 8'b1 << (s % 8)) begin errors++; if (errors < 4) $display("  FAIL  one-hot wrong"); end
      qb_old = qb; qg_old = qg; qo_old = qo;
    end
    $display(" average per step: binary %0.2f   gray %0.2f   one-hot %0.2f",
             real'(tb_sum)/STEPS, real'(tg_sum)/STEPS, real'(to_sum)/STEPS);

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
