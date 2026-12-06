// One header switch cell: a big PMOS from VDD (always on) to VDD1.
// Its buffer passes the enable on to the next cell, 2 ns later.
module sw_cell (input en_in, output on, output en_out);
  assign    on     = en_in;   // the PMOS conducts while enabled
  assign #2 en_out = en_in;   // the next cell turns on 2 ns later
endmodule

// N cells in a daisy chain; ack = the enable after the last cell
module sw_chain #(parameter N = 4) (input en, output ack,
                                    output [N-1:0] on);
  wire [N:0] e;
  assign e[0] = en;
  genvar i;
  generate for (i = 0; i < N; i = i + 1) begin : stage
    sw_cell u (.en_in(e[i]), .on(on[i]), .en_out(e[i+1]));
  end endgenerate
  assign ack = e[N];             // "every switch is on"
endmodule

// Weak chain first (small in-rush), then strong chain (low IR drop)
module sw_weak_strong (input up, output ok,
                       output [3:0] weak_on, strong_on);
  wire mid;                // weak chain's ack = strong chain's enable
  sw_chain #(4) weak   (.en(up),  .ack(mid), .on(weak_on));
  sw_chain #(4) strong (.en(mid), .ack(ok),  .on(strong_on));
endmodule
