// =====================================================================
// A07 · Multi-bit crossing with a 4-phase req/ack handshake
// Notes: ../03_CDC_Basics.md
// =====================================================================
// QUESTION
//   Send an 8-bit value from domain S (source) to domain D (destination).
//   You may NOT put each data bit through its own 2-FF synchronizer
//   (bits could arrive in different cycles → a wrong mixed value).
//
//   Protocol (4-phase):
//     1. S puts data in a holding register and raises req.     (data now frozen)
//     2. D syncs req. On the rising edge of synced req, D copies the data
//        (safe: it has been stable for ≥ 2 D clocks) and raises ack.
//     3. S syncs ack. When it sees ack = 1, it lowers req.
//     4. D sees req = 0, lowers ack. S sees ack = 0 → ready for next.
//
//     req   ___/‾‾‾‾‾‾‾‾‾‾‾‾\_____________
//     ack   ________/‾‾‾‾‾‾‾‾‾‾‾‾‾\________
//     data  ==X  held stable  X==========
//              1       2      3      4
//
//   Outputs: busy_s (S must not send while 1), dvalid_d (1-cycle pulse
//   with dout_d in domain D).
//
// VARIATIONS
//   V1. 2-phase (toggle) handshake: every req TOGGLE is a new transfer.
//       Faster (no return-to-zero) but a bit harder to read.
//   V2. Where would this appear in low-power design? A power controller
//       (PMU) asks a CPU domain "are you idle?" and waits for an ack
//       before switching power off (Part C).
//
// RUN
//   iverilog -g2012 -o sim A07_req_ack_handshake.sv && vvp sim
// =====================================================================

// ------------------------------ SOLUTION -----------------------------
module hs_src (input  logic       clk_s, rst_s_n,
               input  logic       send,          // 1-cycle request from user
               input  logic [7:0] din,
               input  logic       ack,           // async, from domain D
               output logic       req,
               output logic [7:0] data_hold,
               output logic       busy_s);
  typedef enum logic [1:0] {IDLE, WAIT_ACK_HI, WAIT_ACK_LO} st_t;
  st_t  st;
  logic ack_m, ack_s;                            // 2-FF sync of ack

  always_ff @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n) {ack_s, ack_m} <= 2'b00;
    else          {ack_s, ack_m} <= {ack_m, ack};

  always_ff @(posedge clk_s or negedge rst_s_n)
    if (!rst_s_n) begin
      st <= IDLE; req <= 1'b0; data_hold <= '0;
    end else case (st)
      IDLE:        if (send)  begin data_hold <= din; req <= 1'b1; st <= WAIT_ACK_HI; end
      WAIT_ACK_HI: if (ack_s) begin req <= 1'b0; st <= WAIT_ACK_LO; end
      WAIT_ACK_LO: if (!ack_s) st <= IDLE;
      default:     st <= IDLE;
    endcase

  assign busy_s = (st != IDLE);
endmodule

module hs_dst (input  logic       clk_d, rst_d_n,
               input  logic       req,           // async, from domain S
               input  logic [7:0] data_hold,     // async, but STABLE while req=1
               output logic       ack,
               output logic [7:0] dout_d,
               output logic       dvalid_d);
  logic req_m, req_s, req_s_q;

  always_ff @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n) {req_s_q, req_s, req_m} <= 3'b000;
    else          {req_s_q, req_s, req_m} <= {req_s, req_m, req};

  always_ff @(posedge clk_d or negedge rst_d_n)
    if (!rst_d_n) begin ack <= 1'b0; dout_d <= '0; dvalid_d <= 1'b0; end
    else begin
      ack      <= req_s;                 // ack simply follows synced req
      dvalid_d <= req_s & ~req_s_q;      // rising edge of synced req
      if (req_s & ~req_s_q) dout_d <= data_hold;   // safe to sample now
    end
endmodule

// ------------------------------ TESTBENCH ----------------------------
module tb;
  logic clk_s = 0, clk_d = 0, rst_n = 0;
  logic send = 0, req, ack, busy_s, dvalid_d;
  logic [7:0] din = 0, data_hold, dout_d;
  logic [7:0] sent_q [$];
  int errors = 0, received = 0;

  always #5 clk_s = ~clk_s;   // 10 ns
  always #7 clk_d = ~clk_d;   // 14 ns, unrelated

  hs_src S (.clk_s, .rst_s_n(rst_n), .send, .din, .ack, .req, .data_hold, .busy_s);
  hs_dst D (.clk_d, .rst_d_n(rst_n), .req, .data_hold, .ack, .dout_d, .dvalid_d);

  always @(posedge clk_d) if (dvalid_d) begin
    logic [7:0] exp;
    exp = sent_q.pop_front();
    if (dout_d !== exp) begin
      $display("FAIL: got %h exp %h", dout_d, exp); errors++;
    end
    received++;
  end

  initial begin
    repeat (3) @(posedge clk_s);
    rst_n = 1;
    for (int i = 0; i < 12; i++) begin
      @(posedge clk_s);
      while (busy_s) @(posedge clk_s);
      din <= $urandom; send <= 1;
      @(posedge clk_s); send <= 0;
      sent_q.push_back(din);
    end
    while (busy_s) @(posedge clk_s);
    repeat (6) @(posedge clk_d);
    $display("  transfers received = %0d of 12", received);
    if (received != 12) errors++;
    if (errors == 0) $display("All tests passed");
    else             $display("FAILED: %0d errors", errors);
    $finish;
  end
endmodule
