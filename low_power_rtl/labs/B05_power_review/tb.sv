// Lab B05 testbench. You don't need to edit this file.
module tb;
  logic clk = 0, rst_n = 0, valid = 0;
  logic [15:0] din = 0;
  logic ov_bad, ov_good;
  logic [17:0] o_bad, o_good;

  acc_bad  BAD  (.clk, .rst_n, .valid, .din, .out_valid(ov_bad),  .out(o_bad));
  acc_good GOOD (.clk, .rst_n, .valid, .din, .out_valid(ov_good), .out(o_good));

  always #5 clk = ~clk;
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  function automatic int bits_changed(input logic [127:0] now, old);
    bits_changed = 0;
    for (int k = 0; k < 128; k++) if (now[k] !== old[k]) bits_changed++;
  endfunction

  // every register bit of each design
  logic [127:0] regs_bad, regs_good;
  assign regs_bad  = {BAD.d_q,  BAD.v_q,  BAD.cnt,  BAD.sum,  BAD.out_valid,  BAD.out, BAD.dbg_cycles};
  assign regs_good = {GOOD.d_q, GOOD.v_q, GOOD.cnt, GOOD.sum, GOOD.out_valid, GOOD.out};
  // (note: a debug counter left in YOUR design isn't counted here, so delete it anyway!)

  int errors = 0, results = 0, tog_bad = 0, tog_good = 0;
  localparam int CYCLES = 3000;

  initial begin
    logic [127:0] old_bad, old_good;
    @(negedge clk) rst_n = 1;
    @(negedge clk);
    old_bad = regs_bad; old_good = regs_good;
    for (int c = 0; c < CYCLES; c++) begin
      din   = $urandom;                   // garbage unless valid
      valid = ($urandom % 5 == 0);        // 20% valid
      @(negedge clk);
      tog_bad  += bits_changed(regs_bad,  old_bad);
      tog_good += bits_changed(regs_good, old_good);
      old_bad = regs_bad; old_good = regs_good;
      if (ov_bad !== ov_good) begin errors++; if (errors < 5) $display("  FAIL  out_valid differs"); end
      if (ov_bad) begin
        results++;
        if (o_bad !== o_good) begin errors++; if (errors < 5) $display("  FAIL  out = %0d, expected %0d", o_good, o_bad); end
      end
    end

    $display("  cycles: %0d, results compared: %0d", CYCLES, results);
    $display("  register-bit toggles:  before %0d   yours %0d   (%0d%%)", tog_bad, tog_good, 100*tog_good/tog_bad);
    if (tog_good * 2 > tog_bad) begin $display("  FAIL  not enough saving yet: keep fixing"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
endmodule
