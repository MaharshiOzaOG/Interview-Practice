// Lab A07 testbench. You don't need to edit this file.
module tb;
  logic clk_s = 0, clk_d = 0, rst_n = 0;
  logic send = 0, req, ack, busy, dvalid;
  logic [7:0] din = 0, data_hold, dout;

  hs_src S (.clk_s, .rst_n, .send, .din, .ack, .req, .data_hold, .busy);
  hs_dst D (.clk_d, .rst_n, .req, .data_hold, .ack, .dout, .dvalid);

  always #5 clk_s = ~clk_s;      // 10 ns
  always #7 clk_d = ~clk_d;      // 14 ns, unrelated
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  logic [7:0] last_sent;
  int sent = 0, received = 0, errors = 0;

  // Destination: print and check each received byte
  always @(posedge clk_d) if (dvalid) begin
    received++;
    $display("  sent 0x%h   received 0x%h  %s", last_sent, dout,
             (dout === last_sent) ? "" : "<-- FAIL");
    if (dout !== last_sent) errors++;
  end

  initial begin
    repeat (3) @(posedge clk_s);
    rst_n = 1;
    for (int i = 0; i < 6; i++) begin
      @(negedge clk_s);
      while (busy) @(negedge clk_s);        // wait until the source is free
      din = $urandom; send = 1; last_sent = din; sent++;
      @(negedge clk_s);
      send = 0;
    end
    @(negedge clk_s);
    while (busy) @(negedge clk_s);
    repeat (4) @(posedge clk_d);
    if (received != sent) begin $display("  FAIL  sent %0d, received %0d", sent, received); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
  initial begin #20000 $display("  FAIL  timeout (stuck busy?)"); $finish; end
endmodule
