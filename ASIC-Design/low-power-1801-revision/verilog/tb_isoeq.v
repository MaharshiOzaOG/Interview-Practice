`timescale 1ns/1ns
`include "snip_iso.v"
module tb_isoeq;
  reg in, iso_en; wire g0, g1;
  wire m0 = iso_en ? 1'b0 : in;     // your iso_cell, CLAMP = 0
  wire m1 = iso_en ? 1'b1 : in;     // your iso_cell, CLAMP = 1
  iso_clamp0 a (.d(in), .iso_en(iso_en), .q(g0));
  iso_clamp1 b (.d(in), .iso_en(iso_en), .q(g1));
  integer i, j, bad = 0;
  reg [2:0] v; initial v = 3'b0x1;  // placeholder
  initial begin
    for (i = 0; i < 3; i = i + 1) for (j = 0; j < 3; j = j + 1) begin
      in     = (i == 0) ? 1'b0 : (i == 1) ? 1'b1 : 1'bx;
      iso_en = (j == 0) ? 1'b0 : (j == 1) ? 1'b1 : 1'bx;
      #1 if (m0 !== g0 || m1 !== g1) begin bad = bad + 1;
            $display("differ: in=%b iso_en=%b  mux0=%b and=%b  mux1=%b or=%b", in, iso_en, m0, g0, m1, g1); end
    end
    $display("mux form vs gate form: %0d of 9 input combinations (0/1/X) differ", bad);
  end
endmodule
