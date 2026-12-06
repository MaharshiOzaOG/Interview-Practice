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
