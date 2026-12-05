// ============================================================
// Example 1 : Clock gating
//   bad_gate : plain AND gate  (glitches if en changes while clk=1)
//   icg_cell : latch-based Integrated Clock Gate (glitch-free)
// ============================================================

// BAD: never do this in real RTL
module bad_gate (
  input  logic clk,
  input  logic en,
  output logic gclk
);
  assign gclk = clk & en;
endmodule

// GOOD: latch-based ICG (what the std-cell library gives you)
//   - latch is transparent while clk is LOW, holds while clk is HIGH
//   - so en_latched can only change when clk = 0  -> AND output cannot glitch
//   - test_en (scan enable) forces the clock ON during scan shift (DFT)
module icg_cell (
  input  logic clk,
  input  logic en,
  input  logic test_en,
  output logic gclk
);
  logic en_latched;

  always_latch begin
    if (!clk) en_latched = en | test_en;
  end

  assign gclk = clk & en_latched;
endmodule

// A small block that USES the ICG: an 8-bit counter that only
// gets a clock when there is work to do (count_en = 1)
module gated_counter (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       count_en,
  input  logic       test_en,
  output logic [7:0] count
);
  logic gclk;

  icg_cell u_icg (.clk(clk), .en(count_en), .test_en(test_en), .gclk(gclk));

  always_ff @(posedge gclk or negedge rst_n) begin
    if (!rst_n) count <= '0;
    else        count <= count + 1'b1;   // no enable needed: no clock = no update
  end
endmodule
