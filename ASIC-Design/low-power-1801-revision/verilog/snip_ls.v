// Level shifter: logically just a buffer. The job is electrical:
// in swings 0..0.9 V, out swings 0..1.08 V, so it needs BOTH supplies.
module ls_up (input in, vddl_on, vddh_on, output out);
  assign out = (vddl_on && vddh_on) ? in : 1'bx;  // a supply is off -> X
endmodule
