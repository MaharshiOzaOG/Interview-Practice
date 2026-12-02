// Lab A07 · YOUR CODE.  Run: ./run.sh A07

module hs_src (input  logic       clk_s, rst_n,
               input  logic       send,        // user wants to send din
               input  logic [7:0] din,
               input  logic       ack,         // from dest domain (async)
               output logic       req,
               output logic [7:0] data_hold,
               output logic       busy);
  logic ack_m, ack_s;

  // Step 1: sync ack (two flops on clk_s, with reset)
  // TODO

  // Step 2: start (send && !busy) / end (ack_s) a transfer
  // TODO

  // Step 3: busy
  // TODO
endmodule

module hs_dst (input  logic       clk_d, rst_n,
               input  logic       req,          // from source domain (async)
               input  logic [7:0] data_hold,    // stable while req is high
               output logic       ack,
               output logic [7:0] dout,
               output logic       dvalid);      // 1-cycle pulse with new dout
  logic req_m, req_d, req_d_q;

  // Steps 4-6, all in one always_ff on clk_d with reset
  // TODO
endmodule
