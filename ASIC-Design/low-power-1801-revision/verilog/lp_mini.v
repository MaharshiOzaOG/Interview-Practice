// Low-power cells in miniature: switch chain, ICG, retention, isolation
// Run:  iverilog -g2005 -o sim lp_mini.v && vvp sim
`timescale 1ns/1ns
// Isolation clamp: drives a known value while the source domain is off
module iso_clamp0 (input d, iso_en, output q);     // AND type: clamps 0
  assign q = d & ~iso_en;        // iso_en = 1 -> q = 0, even when d is X
endmodule

module iso_clamp1 (input d, iso_en, output q);     // OR type: clamps 1
  assign q = d | iso_en;         // iso_en = 1 -> q = 1
endmodule

// Latch type: holds the last value while isolated
module iso_latch (input d, iso_en, output reg q);
  always @* if (!iso_en) q = d;  // follows d, frozen while iso_en = 1
endmodule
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
// Retention register: main flops on VDD1 (switched)
// + a shadow latch on the always-on supply
module ret_reg #(parameter W = 4) (input clk, pwr_on, save, restore,
                                   input [W-1:0] d, output reg [W-1:0] q);
  reg [W-1:0] shadow;                          // always on: survives off
  always @(posedge save)    shadow <= q;       // 1. save: q -> shadow
  always @(negedge pwr_on)  q      <= 'bx;     // 2. power off: q is lost
  always @(posedge restore) q      <= shadow;  // 3. restore: shadow -> q
  always @(posedge clk) if (pwr_on) q <= d;    //    normal operation
endmodule
// Clock gate = latch + AND. The latch passes en only while clk is low,
// so en can never change halfway through a high clock pulse: no glitch.
module icg (input clk, en, output gclk);
  reg en_l;
  always @* if (!clk) en_l = en;   // transparent while clk = 0
  assign gclk = clk & en_l;
endmodule
// Your lab in miniature: PD1 (switchable) holds a 4-bit counter
module mini_chip (input clk, clk_en, iso_en, save, restore, pso,
                  output [3:0] seen_by_aon, raw_from_pd1, output ack);
  wire [3:0] on, cnt;
  wire gclk;
  sw_chain #(4) psw1 (.en(!pso), .ack(ack), .on(on)); // pso=1: shut off
  wire pwr_on = &on;                // VDD1 is up when every switch is on
  icg     cg (.clk(clk), .en(clk_en), .gclk(gclk));
  ret_reg r  (.clk(gclk), .pwr_on(pwr_on), .save(save), .restore(restore),
              .d(cnt + 4'd1), .q(cnt));
  assign raw_from_pd1 = pwr_on ? cnt : 4'bx;     // a dead domain drives X
  iso_clamp0 iso [3:0] (.d(raw_from_pd1), .iso_en(iso_en),
                        .q(seen_by_aon));       // one ISO cell per bit
endmodule
module tb_mini;
  reg clk = 0, clk_en = 1, iso_en = 0, save = 0, restore = 0, pso = 0;
  wire [3:0] seen, raw; wire ack;
  mini_chip dut (.clk(clk), .clk_en(clk_en), .iso_en(iso_en), .save(save), .restore(restore),
                 .pso(pso), .seen_by_aon(seen), .raw_from_pd1(raw), .ack(ack));
  always #5 clk = ~clk;
  task show(input [8*14-1:0] what);
    $display("%s | cnt=%h  raw_from_pd1=%h  seen_by_aon=%h  ack=%b", what, dut.cnt, raw, seen, ack);
  endtask
  initial begin
    dut.r.q = 0;                // start the counter at 0 (no reset here)
    repeat (5) @(posedge clk); #1    show("running       ");
    // power down: Clock off, Isolate, Save, Off
    clk_en = 0;                  #20 show("1 clock off   ");
    iso_en = 1;                  #10 show("2 isolate     ");
    save = 1; #5 save = 0;       #5  show("3 save        ");
    pso = 1;                     #20 show("4 switch off  ");
    #50                              show("   ...off...  ");
    // power up: On, Restore, de-Isolate, Clock on
    pso = 0; wait (ack);         #1  show("1 on, ack=1   ");
    restore = 1; #5 restore = 0; #5  show("2 restore     ");
    iso_en = 0;                  #10 show("3 de-isolate  ");
    clk_en = 1; repeat (3) @(posedge clk); #1 show("4 clock on    ");
    $finish;
  end
endmodule
