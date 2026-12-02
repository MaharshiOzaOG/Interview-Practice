// Lab A08 testbench. You don't need to edit this file.
module tb;
  localparam int N = 40;
  logic wclk = 0, rclk = 0, rst_n = 0;
  logic winc = 0, rinc = 0, wfull, rempty;
  logic [7:0] wdata = 0, rdata;

  async_fifo dut (.wclk, .wrst_n(rst_n), .winc, .wdata, .wfull,
                  .rclk, .rrst_n(rst_n), .rinc, .rdata, .rempty);

  always #5 wclk = ~wclk;        // writer: 10 ns (faster)
  always #8 rclk = ~rclk;        // reader: 16 ns (slower)
  initial begin $dumpfile("wave.vcd"); $dumpvars(0, tb); end

  int written = 0, read_count = 0, full_cycles = 0, errors = 0;

  // value number i is i*7+3 (easy to predict)
  // Writer: decide on the falling edge; the write happens at the next rising edge.
  always @(negedge wclk) if (rst_n) begin
    if (winc) written++;                   // last cycle's write was accepted
    if (wfull) full_cycles++;
    winc = 0;
    if (!wfull && written < N) begin winc = 1; wdata = written * 7 + 3; end
  end

  // Reader: reads on 3 out of 4 cycles when not empty.
  always @(negedge rclk) if (rst_n) begin
    rinc = 0;
    if (!rempty && ($urandom % 4 != 0)) begin
      logic [7:0] expected;
      expected = read_count * 7 + 3;          // same 8-bit value the writer sent
      if (rdata !== expected) begin
        $display("  FAIL  read #%0d: got %0d, expected %0d", read_count, rdata, expected);
        errors++;
      end
      rinc = 1;
      read_count++;
    end
  end

  initial begin
    repeat (3) @(posedge rclk);
    rst_n = 1;
    wait (read_count == N);
    repeat (5) @(posedge rclk);
    $display("  writer: wrote %0d values, saw FULL on %0d cycles", written, full_cycles);
    if (errors == 0) $display("  reader: read  %0d values, all in the right order", read_count);
    else             $display("  reader: read  %0d values, SOME WRONG", read_count);
    if (full_cycles == 0) begin $display("  FAIL  FIFO never reported full"); errors++; end
    if (rempty !== 1)     begin $display("  FAIL  FIFO should be empty at the end"); errors++; end

    $display("");
    if (errors == 0) $display("ALL TESTS PASSED");
    else             $display("NOT PASSING YET (%0d failed checks) - fix the next TODO and run again", errors);
    $finish;
  end
  initial begin #50000 $display("  FAIL  timeout (FIFO stuck?)"); $display("NOT PASSING YET - fix the next TODO and run again"); $finish; end
endmodule
