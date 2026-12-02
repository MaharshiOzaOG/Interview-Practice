// =====================================================================
// A08 · Asynchronous FIFO with Gray-code pointers (depth 8)
// Notes: ../03_CDC_Basics.md (section 6)
// =====================================================================
// QUESTION
//   Writer runs on wclk, reader runs on rclk (unrelated clocks).
//   Build an 8-entry, 8-bit FIFO with:
//     write side : winc, wdata, wfull
//     read  side : rinc, rdata, rempty
//
// KEY IDEAS
//   1. Pointers have ONE EXTRA bit (4 bits for 8 entries). The extra MSB
//      tells "same slot, but writer has wrapped once more" = full.
//   2. Pointers cross domains in GRAY code: only 1 bit changes per
//      increment, so a 2-FF sync can only ever give the old or the new
//      value, never a garbage mix.
//   3. EMPTY (read side):  rgray_next == synced wgray
//      FULL  (write side): wgray_next == synced rgray with its top 2 bits inverted
//      Flags are pessimistic (the synced pointer is a bit old), which is
//      safe: we might say "full" a little longer than needed, never wrongly
//      say "not full".
//
// VARIATIONS
//   V1. Add `almost_full` (≤ 2 free slots). Hint: convert synced Gray back
//       to binary first, then subtract.
//   V2. Make the depth a parameter (must be a power of 2: why?).
//   V3. Replace the gray pointers with binary ones in a copy of this file.
//       Why can that break in silicon even if simulation passes?
//
// RUN
//   iverilog -g2012 -o sim A08_async_fifo.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module async_fifo #(parameter int W = 8, parameter int A = 3)  // depth = 2**A
 (input  logic         wclk, wrst_n, winc,
  input  logic [W-1:0] wdata,
  output logic         wfull,
  input  logic         rclk, rrst_n, rinc,
  output logic [W-1:0] rdata,
  output logic         rempty);

  logic [W-1:0] mem [0:(1<<A)-1];

  // ---------------- write domain ----------------
  logic [A:0] wbin, wgray, rgray_w1, rgray_w2;
  logic [A:0] wbin_next, wgray_next;
  assign wbin_next  = wbin + (winc & ~wfull);
  assign wgray_next = (wbin_next >> 1) ^ wbin_next;   // binary → Gray

  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) begin wbin <= '0; wgray <= '0; end
    else         begin wbin <= wbin_next; wgray <= wgray_next; end

  always_ff @(posedge wclk)
    if (winc & ~wfull) mem[wbin[A-1:0]] <= wdata;     // low bits = address

  always_ff @(posedge wclk or negedge wrst_n)          // sync read pointer
    if (!wrst_n) {rgray_w2, rgray_w1} <= '0;
    else         {rgray_w2, rgray_w1} <= {rgray_w1, rgray};

  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) wfull <= 1'b0;
    else         wfull <= (wgray_next == {~rgray_w2[A:A-1], rgray_w2[A-2:0]});

  // ---------------- read domain -----------------
  logic [A:0] rbin, rgray, wgray_r1, wgray_r2;
  logic [A:0] rbin_next, rgray_next;
  assign rbin_next  = rbin + (rinc & ~rempty);
  assign rgray_next = (rbin_next >> 1) ^ rbin_next;

  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) begin rbin <= '0; rgray <= '0; end
    else         begin rbin <= rbin_next; rgray <= rgray_next; end

  always_ff @(posedge rclk or negedge rrst_n)          // sync write pointer
    if (!rrst_n) {wgray_r2, wgray_r1} <= '0;
    else         {wgray_r2, wgray_r1} <= {wgray_r1, wgray};

  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) rempty <= 1'b1;                       // empty after reset
    else         rempty <= (rgray_next == wgray_r2);

  assign rdata = mem[rbin[A-1:0]];                     // first-word fall-through
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  localparam int N = 60;
  logic wclk = 0, rclk = 0, rst_n = 0;
  logic winc = 0, rinc = 0, wfull, rempty;
  logic [7:0] wdata = 0, rdata;
  int widx = 0, ridx = 0, errors = 0, full_seen = 0;

  always #5 wclk = ~wclk;    // 10 ns
  always #8 rclk = ~rclk;    // 16 ns (reader slower → FIFO fills up)

  async_fifo dut (.wclk, .wrst_n(rst_n), .winc, .wdata, .wfull,
                  .rclk, .rrst_n(rst_n), .rinc, .rdata, .rempty);

  function automatic logic [7:0] val(int i); return i * 7 + 3; endfunction

  // Writer: decide on negedge; the push happens at the next posedge.
  always @(negedge wclk) if (rst_n) begin
    if (winc) widx++;                       // last push was accepted
    winc = 0;
    if (wfull) full_seen++;
    if (!wfull && widx < N) begin winc = 1; wdata = val(widx); end
  end

  // Reader: decide on negedge; rdata is valid while !rempty.
  always @(negedge rclk) if (rst_n) begin
    rinc = 0;
    if (!rempty && ($urandom % 4 != 0)) begin   // reads 3 out of 4 cycles
      if (rdata !== val(ridx)) begin
        $display("FAIL: read #%0d got %0d exp %0d", ridx, rdata, val(ridx));
        errors++;
      end
      rinc = 1; ridx++;
    end
  end

  initial begin
    repeat (3) @(posedge rclk);
    rst_n = 1;
    wait (ridx == N);
    repeat (5) @(posedge rclk);
    $display("  wrote %0d, read %0d, cycles writer saw FULL = %0d", widx, ridx, full_seen);
    if (full_seen == 0) begin $display("FAIL: never got full"); errors++; end
    if (!rempty)        begin $display("FAIL: not empty at end"); errors++; end
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
  initial begin #200000 $display("FAILED: timeout"); $finish; end
endmodule
