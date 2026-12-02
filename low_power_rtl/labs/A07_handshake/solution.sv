// Lab A07 · SOLUTION

module hs_src (input  logic       clk_s, rst_n,
               input  logic       send,
               input  logic [7:0] din,
               input  logic       ack,
               output logic       req,
               output logic [7:0] data_hold,
               output logic       busy);
  logic ack_m, ack_s;

  // Step 1: bring ack into our clock domain
  always_ff @(posedge clk_s or negedge rst_n)
    if (!rst_n) begin ack_m <= 1'b0; ack_s <= 1'b0; end
    else        begin ack_m <= ack;  ack_s <= ack_m; end

  // Step 2: start / end a transfer
  always_ff @(posedge clk_s or negedge rst_n)
    if (!rst_n) begin
      req       <= 1'b0;
      data_hold <= '0;
    end else if (send && !busy) begin   // ① freeze data, raise req
      data_hold <= din;
      req       <= 1'b1;
    end else if (ack_s) begin           // ③ dest got it, drop req
      req       <= 1'b0;
    end

  // Step 3: busy until the whole 4-phase cycle is over
  assign busy = req | ack_s;
endmodule

module hs_dst (input  logic       clk_d, rst_n,
               input  logic       req,
               input  logic [7:0] data_hold,
               output logic       ack,
               output logic [7:0] dout,
               output logic       dvalid);
  logic req_m, req_d, req_d_q;

  always_ff @(posedge clk_d or negedge rst_n)
    if (!rst_n) begin
      req_m <= 1'b0;  req_d <= 1'b0;  req_d_q <= 1'b0;
      ack   <= 1'b0;  dout  <= '0;    dvalid  <= 1'b0;
    end else begin
      // Step 4: sync req + one delay for edge detect
      req_m   <= req;
      req_d   <= req_m;
      req_d_q <= req_d;
      // Step 5: new request → copy data, pulse dvalid
      dvalid  <= req_d & ~req_d_q;
      if (req_d & ~req_d_q) dout <= data_hold;
      // Step 6: ack simply follows req   (② raise, ④ drop)
      ack     <= req_d;
    end
endmodule
