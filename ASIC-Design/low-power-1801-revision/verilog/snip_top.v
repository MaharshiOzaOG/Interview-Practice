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
