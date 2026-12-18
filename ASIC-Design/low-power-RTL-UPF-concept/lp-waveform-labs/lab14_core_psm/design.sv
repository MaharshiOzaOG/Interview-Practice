`timescale 1ns/1ps
// Lab 14 - Power-collapsing one CPU core: the PSM, the Q-channel handshake,
// retention of the branch-predictor state, reset and isolation order.
// Pairs with guide section 18 (CPU low-power states and the PSM handshake).
//
// Power-down, as the PSM runs it:
//   core executes WFI (standbywfi = 1) for 4 cycles  ->  QREQn = 0 (ask the core
//   to go quiescent)  ->  QACCEPTn = 0: go on   |   QDENY = 1: give up, QREQn = 1
//   -> clock off -> isolation on -> SAVE pulse -> core reset on -> switches off
//   -> wait sw_ack = 0 -> OFF
// Power-up, on an interrupt (irq):
//   switches on -> wait sw_ack = 1 -> RESTORE pulse -> clock on -> core reset off
//   -> isolation off -> QREQn = 1 -> wait QACCEPTn = 1 -> RUN
//
// BUG = 0 : correct
// BUG = 1 : the PSM does not look at QDENY; it waits 3 cycles and goes on
// BUG = 2 : the branch-predictor register was given a reset like every other
//           flop, so the core reset (held through RESTORE) wipes the restored value

// ---------------------------------------------------------------- the core
// Lives in the switchable domain PD_CORE. When pwr_ok = 0 every flop and every
// output is X (that is what power-aware simulation does to a dead domain).
module core_model #(parameter BUG = 0) (
  input  wire       clk,            // gated core clock
  input  wire       rst_n,          // core reset, from the PSM
  input  wire       pwr_ok,         // domain is powered (switch ack)
  input  wire       wfi,            // software executed WFI (testbench)
  input  wire       snoop_req,      // a coherent snoop arrives (testbench)
  input  wire [7:0] bp_train,       // branch outcomes to learn (testbench)
  input  wire       save, restore,  // retention controls, from the PSM
  input  wire       qreq_n,         // Q-channel request, from the PSM
  output reg        qaccept_n,      // Q-channel accept (active low)
  output reg        qdeny,          // Q-channel deny
  output wire       standbywfi,
  output reg        snoop_ack,
  output reg        bus_valid,      // a request towards the interconnect
  output reg  [7:0] bp_state,       // branch-predictor history: RETAINED
  output reg  [7:0] pipe            // pipeline state: not retained
);
  reg [7:0] bp_shadow;              // retention latch, on the always-on supply
  reg [3:0] snoop_cnt;              // a snoop takes 10 core cycles to answer

  assign standbywfi = pwr_ok ? wfi : 1'bx;

  // Retention latch: keeps its value with the domain off.
  always @(posedge save) bp_shadow <= bp_state;

  // Non-retained flops: X when power is off; the reset is asynchronous, so a
  // reset held during power-up gives clean values as soon as power is good.
  always @(posedge clk or negedge rst_n or negedge pwr_ok or posedge pwr_ok)
    if (!pwr_ok)     begin pipe <= 8'hxx; bus_valid <= 1'bx; snoop_ack <= 1'bx; snoop_cnt <= 4'hx; end
    else if (!rst_n) begin pipe <= 8'h00; bus_valid <= 1'b0; snoop_ack <= 1'b0; snoop_cnt <= 4'd0; end
    else begin
      pipe      <= wfi ? pipe : pipe + 8'd1;
      bus_valid <= !wfi;
      if (!snoop_req)              begin snoop_cnt <= 4'd0; snoop_ack <= 1'b0; end
      else if (snoop_cnt == 4'd9)  snoop_ack <= 1'b1;
      else                         snoop_cnt <= snoop_cnt + 4'd1;
    end

  // Retained flop. RESTORE copies the shadow back while the clock is stopped.
  // Correct: no reset on it (the core reset must not wipe a restored value).
  always @(posedge clk or posedge restore or negedge rst_n or negedge pwr_ok)
    if (!pwr_ok)                   bp_state <= 8'hxx;
    else if (BUG == 2 && !rst_n)   bp_state <= 8'h00;          // BUG 2
    else if (restore)              bp_state <= bp_shadow;
    else if (rst_n && !wfi)        bp_state <= {bp_state[6:0], ^bp_train} ^ bp_train;

  // Q-channel, device side. Accept only if nothing is going on (QACTIVE = 0).
  // Out of reset QACCEPTn takes the value of QREQn (both low = still stopped).
  wire qactive = snoop_req | !wfi;
  always @(posedge clk or negedge rst_n or negedge pwr_ok or posedge pwr_ok)
    if (!pwr_ok)     begin qaccept_n <= 1'bx; qdeny <= 1'bx; end
    else if (!rst_n) begin qaccept_n <= qreq_n; qdeny <= 1'b0; end
    else if (!qreq_n && qaccept_n && !qdeny) begin       // new request
      if (!qactive) qaccept_n <= 1'b0;                   // accept
      else          qdeny     <= 1'b1;                   // deny
    end else if (qreq_n) begin                           // request withdrawn
      qaccept_n <= 1'b1; qdeny <= 1'b0;
    end
endmodule

// ---------------------------------------------- isolation cells (in PD_AON)
// Clamp values chosen so the always-on side sees "core is quiet":
// no bus request, Q-channel still accepted (QACCEPTn = 0), no deny.
module iso_cells (
  input  wire iso_en,
  input  wire bus_valid_i, qaccept_n_i, qdeny_i, standbywfi_i, snoop_ack_i,
  output wire bus_valid_o, qaccept_n_o, qdeny_o, standbywfi_o, snoop_ack_o
);
  assign bus_valid_o  = iso_en ? 1'b0 : bus_valid_i;
  assign qaccept_n_o  = iso_en ? 1'b0 : qaccept_n_i;
  assign qdeny_o      = iso_en ? 1'b0 : qdeny_i;
  assign standbywfi_o = iso_en ? 1'b1 : standbywfi_i;
  assign snoop_ack_o  = iso_en ? 1'b0 : snoop_ack_i;
endmodule

// ---------------------------------------------------- the PSM (in PD_AON)
module core_psm #(parameter BUG = 0) (
  input  wire clk, rst_n,
  input  wire standbywfi, qaccept_n, qdeny, irq, sw_ack,
  output reg  qreq_n, clk_en, iso_en, save, restore, core_rst_n, sw_en,
  output reg  [3:0] st,
  output reg  wake_pend
);
  localparam RUN = 4'd0,  QREQ = 4'd1,  CLK_OFF = 4'd2, ISO_ON = 4'd3, SAVE = 4'd4,
             RST_ON = 4'd5, SW_OFF = 4'd6, OFF = 4'd7,  SW_ON = 4'd8,  RESTORE = 4'd9,
             CLK_ON = 4'd10, RST_OFF = 4'd11, ISO_OFF = 4'd12, QEXIT = 4'd13, ABORT = 4'd14;
  reg [2:0] idle_cnt, wait_cnt;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      st <= RUN; qreq_n <= 1'b1; clk_en <= 1'b1; iso_en <= 1'b0; save <= 1'b0;
      restore <= 1'b0; core_rst_n <= 1'b1; sw_en <= 1'b1; idle_cnt <= 3'd0;
      wait_cnt <= 3'd0; wake_pend <= 1'b0;
    end else begin
      save <= 1'b0; restore <= 1'b0;
      if (irq && st != RUN) wake_pend <= 1'b1;          // never lose a wake
      case (st)
        RUN:     begin
                   idle_cnt <= standbywfi ? idle_cnt + 3'd1 : 3'd0;
                   if (standbywfi && idle_cnt == 3'd3) begin qreq_n <= 1'b0; st <= QREQ; wait_cnt <= 3'd0; end
                 end
        QREQ:    if (BUG == 1) begin                     // BUG 1: blind wait
                   wait_cnt <= wait_cnt + 3'd1;
                   if (wait_cnt == 3'd2) begin clk_en <= 1'b0; st <= CLK_OFF; end
                 end else if (!qaccept_n) begin clk_en <= 1'b0; st <= CLK_OFF; end
                 else if (qdeny)         begin qreq_n <= 1'b1; st <= ABORT; end
        ABORT:   if (!qdeny) begin st <= RUN; idle_cnt <= 3'd0; end
        CLK_OFF: begin iso_en <= 1'b1;     st <= ISO_ON;  end
        ISO_ON:  begin save <= 1'b1;       st <= SAVE;    end
        SAVE:    begin core_rst_n <= 1'b0; st <= RST_ON;  end
        RST_ON:  begin sw_en <= 1'b0;      st <= SW_OFF;  end
        SW_OFF:  if (!sw_ack) st <= OFF;
        OFF:     if (irq || wake_pend) begin sw_en <= 1'b1; wake_pend <= 1'b0; st <= SW_ON; end
        SW_ON:   if (sw_ack) begin restore <= 1'b1; st <= RESTORE; end
        RESTORE: begin clk_en <= 1'b1; st <= CLK_ON; end
        CLK_ON:  if (BUG == 2) begin iso_en <= 1'b0; st <= ISO_OFF; end   // BUG 2
                 else          begin core_rst_n <= 1'b1; st <= RST_OFF; end
        RST_OFF: if (BUG == 2) begin qreq_n <= 1'b1; st <= QEXIT; end
                 else          begin iso_en <= 1'b0; st <= ISO_OFF; end
        ISO_OFF: if (BUG == 2) begin core_rst_n <= 1'b1; st <= RST_OFF; end
                 else          begin qreq_n <= 1'b1; st <= QEXIT; end
        QEXIT:   if (qaccept_n) begin st <= RUN; idle_cnt <= 3'd0; end
        default: st <= RUN;
      endcase
    end
endmodule

// ----------------------------------------------- power switch with an ack
module core_switch (input wire clk, rst_n, sw_en, output reg sw_ack);
  reg [1:0] d;
  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin d <= 2'b11; sw_ack <= 1'b1; end
    else        begin d <= {d[0], sw_en}; sw_ack <= d[1]; end      // 3-cycle chain
endmodule

// ------------------------------------------------------------- top level
module core_top #(parameter BUG = 0) (
  input  wire       clk, rst_n, wfi, snoop_req, irq,
  input  wire [7:0] bp_train,
  output wire [3:0] psm_st,
  output wire       fab_bus_valid, fab_snoop_ack, fab_qaccept_n, fab_qdeny, fab_standbywfi
);
  wire qreq_n, clk_en, iso_en, save, restore, core_rst_n, sw_en, sw_ack, wake_pend;
  wire core_clk = clk & clk_en;          // stands in for an ICG cell
  wire c_qaccept_n, c_qdeny, c_standbywfi, c_snoop_ack, c_bus_valid;
  wire [7:0] bp_state, pipe;
  core_psm #(.BUG(BUG)) u_psm (.clk(clk), .rst_n(rst_n), .standbywfi(fab_standbywfi),
    .qaccept_n(fab_qaccept_n), .qdeny(fab_qdeny), .irq(irq), .sw_ack(sw_ack),
    .qreq_n(qreq_n), .clk_en(clk_en), .iso_en(iso_en), .save(save), .restore(restore),
    .core_rst_n(core_rst_n), .sw_en(sw_en), .st(psm_st), .wake_pend(wake_pend));
  core_switch u_sw (.clk(clk), .rst_n(rst_n), .sw_en(sw_en), .sw_ack(sw_ack));
  core_model #(.BUG(BUG)) u_core (.clk(core_clk), .rst_n(core_rst_n), .pwr_ok(sw_ack), .wfi(wfi),
    .snoop_req(snoop_req), .bp_train(bp_train), .save(save), .restore(restore),
    .qreq_n(qreq_n), .qaccept_n(c_qaccept_n), .qdeny(c_qdeny), .standbywfi(c_standbywfi),
    .snoop_ack(c_snoop_ack), .bus_valid(c_bus_valid), .bp_state(bp_state), .pipe(pipe));
  iso_cells u_iso (.iso_en(iso_en), .bus_valid_i(c_bus_valid), .qaccept_n_i(c_qaccept_n),
    .qdeny_i(c_qdeny), .standbywfi_i(c_standbywfi), .snoop_ack_i(c_snoop_ack),
    .bus_valid_o(fab_bus_valid), .qaccept_n_o(fab_qaccept_n), .qdeny_o(fab_qdeny),
    .standbywfi_o(fab_standbywfi), .snoop_ack_o(fab_snoop_ack));
endmodule
