`timescale 1ns/1ps
// Lab 15 - One RTL, two UPFs: a cluster PSM against a mobile and a server
// power-state table. Pairs with guide sections 17 (UPF at CPU scale) and 18 (CPU low-power states).
//
// The cluster has two cores (PD_C0, PD_C1) and a shared L2 (PD_L2).
// The PSM has one configuration input, l2_off_en (a strap or a fuse/register
// bit in a real chip): may the L2 be powered off once both cores are off?
//
// The UPF decides what the silicon allows:
//   VARIANT = 0, mobile UPF: the PST has a state with the L2 off, so the UPF
//               puts isolation cells on the L2 outputs.
//   VARIANT = 1, server UPF: the L2 is never off (it must answer snoops from
//               other clusters), so the PST has no L2-off state and the UPF
//               puts NO isolation on the L2 outputs.
// Both are modelled below: the isolation cells exist only when VARIANT = 0,
// and pst_check flags any state the variant's PST does not list.
//
// BUG = 0 : the strap matches the UPF (l2_off_en = 1 for mobile, 0 for server)
// BUG = 1 : the server chip ships with the mobile strap (l2_off_en = 1)

// ------------------------------------------------- a switchable domain
// Power ack follows the enable after 2 cycles. Output is X while off.
module pd_model (input wire clk, rst_n, sw_en, output reg ack);
  reg d;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin d <= 1'b1; ack <= 1'b1; end
    else        begin d <= sw_en; ack <= d; end
endmodule

// --------------------------------------------------------- the L2
// Answers a snoop from another cluster one cycle later. Flush takes 6 cycles.
module l2_model (
  input  wire clk, rst_n, pwr_ok, snoop_in, flush_req,
  output reg  snoop_resp, flush_done
);
  reg [2:0] cnt;
  always @(posedge clk or negedge rst_n or negedge pwr_ok or posedge pwr_ok)
    if (!pwr_ok)     begin snoop_resp <= 1'bx; flush_done <= 1'bx; cnt <= 3'bx; end
    else if (!rst_n) begin snoop_resp <= 1'b0; flush_done <= 1'b0; cnt <= 3'd0; end
    else begin
      snoop_resp <= snoop_in;
      if (!flush_req)       begin cnt <= 3'd0; flush_done <= 1'b0; end
      else if (cnt == 3'd5) flush_done <= 1'b1;
      else                  cnt <= cnt + 3'd1;
    end
endmodule

// ------------------------------------------------ the cluster PSM
module cluster_psm (
  input  wire clk, rst_n,
  input  wire l2_off_en,                 // configuration: L2 may collapse
  input  wire c0_sleep, c1_sleep,        // per-core requests (levels)
  input  wire c0_ack, c1_ack, l2_ack,
  input  wire l2_flush_done,
  output reg  c0_sw, c1_sw, l2_sw, l2_iso, l2_flush_req, l2_rst_n,
  output reg  [2:0] st
);
  localparam RUN = 3'd0, FLUSH = 3'd1, L2_ISO = 3'd2, L2_OFF = 3'd3, L2_UP = 3'd4, L2_REL = 3'd5;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      c0_sw <= 1'b1; c1_sw <= 1'b1; l2_sw <= 1'b1; l2_iso <= 1'b0;
      l2_flush_req <= 1'b0; l2_rst_n <= 1'b1; st <= RUN;
    end else case (st)
      RUN: begin
        // cores: simple on/off (Lab 14 shows the full core sequence)
        c0_sw <= !c0_sleep;
        c1_sw <= !c1_sleep;
        if (c0_sleep && c1_sleep && !c0_ack && !c1_ack && l2_off_en) begin
          l2_flush_req <= 1'b1; st <= FLUSH;
        end
      end
      FLUSH:  if (l2_flush_done) begin l2_flush_req <= 1'b0; l2_iso <= 1'b1; st <= L2_ISO; end
      L2_ISO: begin l2_rst_n <= 1'b0; l2_sw <= 1'b0; st <= L2_OFF; end
      L2_OFF: if (!c0_sleep || !c1_sleep) begin l2_sw <= 1'b1; st <= L2_UP; end
      L2_UP:  if (l2_ack) begin l2_rst_n <= 1'b1; st <= L2_REL; end
      L2_REL: begin l2_iso <= 1'b0; st <= RUN; end   // cores power up from RUN
      default: st <= RUN;
    endcase
endmodule

// ------------------------------------- the PST of each UPF, as a checker
// mobile: {C0, C1, L2} legal = L2 on with any cores, or all three off
// server: L2 is always on; cores any
module pst_check #(parameter VARIANT = 0) (
  input  wire clk, rst_n, c0, c1, l2,
  output reg  illegal
);
  wire legal = (VARIANT == 0) ? (l2 || (!c0 && !c1)) : l2;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) illegal <= 1'b0;
    else        illegal <= !legal;
endmodule

// -------------------------------------------------------- top level
module cluster_top #(parameter VARIANT = 0, parameter BUG = 0) (
  input  wire clk, rst_n, c0_sleep, c1_sleep, ext_snoop,
  output wire fab_snoop_resp, illegal, c0_on, c1_on, l2_on,
  output wire [2:0] psm_st
);
  // the strap: what the RTL was configured to do
  wire l2_off_en = (BUG == 1) ? 1'b1 : (VARIANT == 0);
  wire c0_sw, c1_sw, l2_sw, l2_iso, l2_flush_req, l2_rst_n, l2_flush_done, l2_snoop_resp;
  cluster_psm u_psm (.clk(clk), .rst_n(rst_n), .l2_off_en(l2_off_en),
    .c0_sleep(c0_sleep), .c1_sleep(c1_sleep), .c0_ack(c0_on), .c1_ack(c1_on), .l2_ack(l2_on),
    .l2_flush_done(l2_flush_done), .c0_sw(c0_sw), .c1_sw(c1_sw), .l2_sw(l2_sw),
    .l2_iso(l2_iso), .l2_flush_req(l2_flush_req), .l2_rst_n(l2_rst_n), .st(psm_st));
  pd_model u_c0 (.clk(clk), .rst_n(rst_n), .sw_en(c0_sw), .ack(c0_on));
  pd_model u_c1 (.clk(clk), .rst_n(rst_n), .sw_en(c1_sw), .ack(c1_on));
  pd_model u_l2p (.clk(clk), .rst_n(rst_n), .sw_en(l2_sw), .ack(l2_on));
  l2_model u_l2 (.clk(clk), .rst_n(rst_n & l2_rst_n), .pwr_ok(l2_on), .snoop_in(ext_snoop),
    .flush_req(l2_flush_req), .snoop_resp(l2_snoop_resp), .flush_done(l2_flush_done));
  // what each UPF inserts on the L2 -> fabric crossing
  generate if (VARIANT == 0) begin : g_iso_mobile
    assign fab_snoop_resp = l2_iso ? 1'b0 : l2_snoop_resp;   // clamp 0
  end else begin : g_no_iso_server
    assign fab_snoop_resp = l2_snoop_resp;                   // no cell: PST says never off
  end endgenerate
  pst_check #(.VARIANT(VARIANT)) u_pst (.clk(clk), .rst_n(rst_n), .c0(c0_on), .c1(c1_on),
    .l2(l2_on), .illegal(illegal));
endmodule
