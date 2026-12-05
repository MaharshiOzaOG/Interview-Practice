// ============================================================
// Example 5 : Power-aware UVM testbench (UVM 1.2)
// DUT       : pg_top from Example 2  (paste Example 2 design.sv as design.sv)
// EDA Playground settings:
//   Testbench + Design : SystemVerilog/Verilog
//   UVM / OVM          : UVM 1.2
//   Tools & Simulators : Aldec Riviera-PRO (or Synopsys VCS)
//   Run options        : +UVM_TESTNAME=pg_random_test   (or pg_power_stress_test)
// ============================================================
`include "uvm_macros.svh"
import uvm_pkg::*;
import pmu_pkg::*;

// ------------------------------------------------------------
// Interface (+ white-box probes of the power domain)
// ------------------------------------------------------------
interface pg_if (input logic clk);
  logic       rst_n;
  logic       pwr_down_req, pwr_up_req;
  logic       wr_ctx, wr_acc;
  logic [7:0] wdata;
  logic [7:0] dout_iso;
  logic       dvalid_iso;
  pmu_state_e pmu_state;
  // probes (connected with hierarchical assigns in tb_top)
  logic       vdd_on, iso_en;
  logic [7:0] ctx, acc;
endinterface

// ------------------------------------------------------------
// Sequence item : one "operation" on the DUT
// ------------------------------------------------------------
typedef enum {WR_CTX, ADD_ACC, PWR_DOWN, PWR_UP, IDLE} pg_op_e;

class pg_item extends uvm_sequence_item;
  rand pg_op_e      op;
  rand logic [7:0]  data;
  rand int unsigned idle;

  // ---- constraints (the interesting part) ----
  constraint c_op   { op dist { WR_CTX := 30, ADD_ACC := 30,
                                PWR_DOWN := 15, PWR_UP := 15, IDLE := 10 }; }
  // corner values get extra weight: they are what retention bugs hide behind
  constraint c_data { data dist { 8'h00 := 10, 8'hFF := 10, 8'hA5 := 5,
                                  [8'h01:8'hFE] :/ 75 }; }
  constraint c_idle { idle inside {[0:3]}; idle == 0 -> op != IDLE; }

  `uvm_object_utils_begin(pg_item)
    `uvm_field_enum(pg_op_e, op, UVM_ALL_ON)
    `uvm_field_int(data, UVM_ALL_ON)
    `uvm_field_int(idle, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "pg_item"); super.new(name); endfunction
endclass

// Monitor transaction : what actually happened
typedef enum {EV_WRITE_CTX, EV_WRITE_ACC, EV_OFF_DONE, EV_ON_DONE, EV_SAMPLE} pg_ev_e;

class pg_obs extends uvm_object;
  pg_ev_e     ev;
  logic [7:0] data;          // write data
  pmu_state_e state;         // PMU state when it happened
  logic [7:0] dout_iso, ctx, acc;
  logic       dvalid_iso, vdd_on, iso_en;
  `uvm_object_utils(pg_obs)
  function new(string name = "pg_obs"); super.new(name); endfunction
endclass

// ------------------------------------------------------------
// Sequencer / Driver
// ------------------------------------------------------------
typedef uvm_sequencer #(pg_item) pg_sequencer;

class pg_driver extends uvm_driver #(pg_item);
  `uvm_component_utils(pg_driver)
  virtual pg_if vif;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void build_phase(uvm_phase phase);
    if (!uvm_config_db#(virtual pg_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not set")
  endfunction

  task run_phase(uvm_phase phase);
    vif.pwr_down_req <= 0; vif.pwr_up_req <= 0;
    vif.wr_ctx <= 0; vif.wr_acc <= 0; vif.wdata <= 0;
    wait (vif.rst_n === 1'b1);
    wait (vif.pmu_state == S_ON);                 // cold boot done
    forever begin
      seq_item_port.get_next_item(req);
      drive(req);
      seq_item_port.item_done();
    end
  endtask

  task drive(pg_item it);
    @(negedge vif.clk);
    case (it.op)
      WR_CTX : begin vif.wr_ctx <= 1; vif.wdata <= it.data;
                     @(negedge vif.clk) vif.wr_ctx <= 0; end
      ADD_ACC: begin vif.wr_acc <= 1; vif.wdata <= it.data;
                     @(negedge vif.clk) vif.wr_acc <= 0; end
      PWR_DOWN: if (vif.pmu_state == S_ON) begin     // ignored unless ON
                  vif.pwr_down_req <= 1;
                  @(negedge vif.clk) vif.pwr_down_req <= 0;
                  wait (vif.pmu_state == S_OFF);
                end
      PWR_UP  : if (vif.pmu_state == S_OFF) begin    // ignored unless OFF
                  vif.pwr_up_req <= 1;
                  @(negedge vif.clk) vif.pwr_up_req <= 0;
                  wait (vif.pmu_state == S_ON);
                end
      IDLE    : ;
    endcase
    repeat (it.idle) @(negedge vif.clk);
  endtask
endclass

// ------------------------------------------------------------
// Monitor
// ------------------------------------------------------------
class pg_monitor extends uvm_monitor;
  `uvm_component_utils(pg_monitor)
  virtual pg_if vif;
  uvm_analysis_port #(pg_obs) ap;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void build_phase(uvm_phase phase);
    ap = new("ap", this);
    if (!uvm_config_db#(virtual pg_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "virtual interface not set")
  endfunction

  function pg_obs snap(pg_ev_e ev);
    pg_obs o = pg_obs::type_id::create("o");
    o.ev = ev;            o.data = vif.wdata;      o.state = vif.pmu_state;
    o.dout_iso = vif.dout_iso; o.dvalid_iso = vif.dvalid_iso;
    o.ctx = vif.ctx;      o.acc = vif.acc;
    o.vdd_on = vif.vdd_on; o.iso_en = vif.iso_en;
    return o;
  endfunction

  task run_phase(uvm_phase phase);
    pmu_state_e prev = S_SW_ON;
    wait (vif.rst_n === 1'b1);
    forever begin
      @(posedge vif.clk);                     // inputs are sampled here
      if (vif.wr_ctx) ap.write(snap(EV_WRITE_CTX));
      if (vif.wr_acc) ap.write(snap(EV_WRITE_ACC));
      @(negedge vif.clk);                     // outputs have settled here
      if (vif.pmu_state == S_OFF && prev != S_OFF) ap.write(snap(EV_OFF_DONE));
      if (vif.pmu_state == S_ON  && prev != S_ON ) ap.write(snap(EV_ON_DONE));
      ap.write(snap(EV_SAMPLE));
      prev = vif.pmu_state;
    end
  endtask
endclass

// ------------------------------------------------------------
// Agent
// ------------------------------------------------------------
class pg_agent extends uvm_agent;
  `uvm_component_utils(pg_agent)
  pg_sequencer sqr;
  pg_driver    drv;
  pg_monitor   mon;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  function void build_phase(uvm_phase phase);
    sqr = pg_sequencer::type_id::create("sqr", this);
    drv = pg_driver   ::type_id::create("drv", this);
    mon = pg_monitor  ::type_id::create("mon", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

// ------------------------------------------------------------
// Scoreboard : reference model of a power-gated domain
// ------------------------------------------------------------
class pg_scoreboard extends uvm_subscriber #(pg_obs);
  `uvm_component_utils(pg_scoreboard)
  bit         m_on = 1;            // model: domain powered & clocked
  logic [7:0] m_ctx = 0, m_acc = 0, m_saved = 0;
  int         n_checks, n_errors, n_cycles_pwr;

  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void chk(bit ok, string msg);
    n_checks++;
    if (!ok) begin n_errors++; `uvm_error("SCB", msg) end
  endfunction

  function void write(pg_obs t);
    case (t.ev)
      // writes only take effect while the domain is ON (clock running)
      EV_WRITE_CTX: if (m_on && t.state == S_ON) m_ctx = t.data;
      EV_WRITE_ACC: if (m_on && t.state == S_ON) m_acc = m_acc + t.data;

      EV_OFF_DONE: begin
        m_saved = m_ctx;            // retention: ctx is saved
        m_on    = 0;
        chk(t.iso_en == 1,                 "OFF but isolation not enabled");
        chk(t.dout_iso == 0 && t.dvalid_iso == 0,
            $sformatf("OFF: outputs not clamped (dout=%h v=%b)", t.dout_iso, t.dvalid_iso));
      end

      EV_ON_DONE: begin
        m_on  = 1;
        m_ctx = m_saved;            // retained register restored
        m_acc = 0;                  // non-retained register reset
        n_cycles_pwr++;
        chk(t.ctx === m_ctx, $sformatf("retention: ctx=%h exp %h", t.ctx, m_ctx));
        chk(t.acc === 8'h00, $sformatf("non-retained acc=%h exp 00", t.acc));
      end

      EV_SAMPLE: begin
        chk(!$isunknown({t.dout_iso, t.dvalid_iso}), "X on isolated outputs");
        if (!t.vdd_on)
          chk(t.iso_en && t.dout_iso == 0 && t.dvalid_iso == 0,
              "domain unpowered but outputs not isolated/clamped");
        if (t.state == S_ON && m_on)
          chk(t.dout_iso === (m_ctx ^ m_acc),
              $sformatf("dout=%h exp %h", t.dout_iso, m_ctx ^ m_acc));
      end
    endcase
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("SCB", $sformatf("checks=%0d errors=%0d power-cycles=%0d",
              n_checks, n_errors, n_cycles_pwr), UVM_NONE)
  endfunction
endclass

// ------------------------------------------------------------
// Functional coverage
// ------------------------------------------------------------
class pg_coverage extends uvm_subscriber #(pg_obs);
  `uvm_component_utils(pg_coverage)
  pg_ev_e     ev;
  pmu_state_e st;
  logic [7:0] data, saved_ctx;
  bit         dom_on;

  covergroup cg_power;
    // every PMU state visited
    cp_state : coverpoint st;
    // power event ordering: off->on, on->off, back-to-back cycles
    cp_pwr_ev : coverpoint ev iff (ev inside {EV_OFF_DONE, EV_ON_DONE}) {
      bins off       = {EV_OFF_DONE};
      bins on        = {EV_ON_DONE};
      bins off_on    = (EV_OFF_DONE => EV_ON_DONE);
      bins two_cycles= (EV_OFF_DONE => EV_ON_DONE => EV_OFF_DONE => EV_ON_DONE);
    }
  endgroup

  covergroup cg_retention;
    // value that was retained across a power cycle
    cp_saved : coverpoint saved_ctx {
      bins zero = {8'h00};
      bins ones = {8'hFF};
      bins alt  = {8'hA5, 8'h5A};
      bins other= default;
    }
  endgroup

  covergroup cg_traffic;
    cp_kind : coverpoint ev { bins wr_ctx = {EV_WRITE_CTX}; bins wr_acc = {EV_WRITE_ACC}; }
    cp_on   : coverpoint dom_on { bins on = {1}; bins off = {0}; }
    // "write while the domain is OFF" is an important corner case
    x_kind_on : cross cp_kind, cp_on;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_power = new(); cg_retention = new(); cg_traffic = new();
  endfunction

  function void write(pg_obs t);
    ev = t.ev; st = t.state; data = t.data;
    dom_on = (t.state == S_ON);
    if (t.ev == EV_SAMPLE) cg_power.sample();          // state coverage
    if (t.ev inside {EV_OFF_DONE, EV_ON_DONE}) begin
      cg_power.sample();
      if (t.ev == EV_ON_DONE) begin saved_ctx = t.ctx; cg_retention.sample(); end
    end
    if (t.ev inside {EV_WRITE_CTX, EV_WRITE_ACC}) cg_traffic.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("COV", $sformatf("power=%0.1f%%  retention=%0.1f%%  traffic=%0.1f%%",
              cg_power.get_coverage(), cg_retention.get_coverage(),
              cg_traffic.get_coverage()), UVM_NONE)
  endfunction
endclass

// ------------------------------------------------------------
// Environment
// ------------------------------------------------------------
class pg_env extends uvm_env;
  `uvm_component_utils(pg_env)
  pg_agent      agt;
  pg_scoreboard scb;
  pg_coverage   cov;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  function void build_phase(uvm_phase phase);
    agt = pg_agent     ::type_id::create("agt", this);
    scb = pg_scoreboard::type_id::create("scb", this);
    cov = pg_coverage  ::type_id::create("cov", this);
  endfunction
  function void connect_phase(uvm_phase phase);
    agt.mon.ap.connect(scb.analysis_export);
    agt.mon.ap.connect(cov.analysis_export);
  endfunction
endclass

// ------------------------------------------------------------
// Sequences
// ------------------------------------------------------------
class pg_random_seq extends uvm_sequence #(pg_item);
  `uvm_object_utils(pg_random_seq)
  rand int unsigned n;
  constraint c_n { n inside {[100:200]}; }
  function new(string name = "pg_random_seq"); super.new(name); endfunction
  task body();
    repeat (n) begin
      req = pg_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_error("RAND", "randomize failed")
      finish_item(req);
    end
  endtask
endclass

// Directed-random: write a value, power-cycle, repeat (in-line constraints)
class pg_power_stress_seq extends uvm_sequence #(pg_item);
  `uvm_object_utils(pg_power_stress_seq)
  function new(string name = "pg_power_stress_seq"); super.new(name); endfunction

  // one operation; data is random unless the caller pins it
  task do_op(pg_op_e o, bit pin = 0, logic [7:0] v = 0);
    req = pg_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { op == o; idle <= 1; pin -> data == v; })
      `uvm_error("RAND", "randomize failed")
    finish_item(req);
  endtask

  task power_cycle_with(bit pin, logic [7:0] v);
    do_op(WR_CTX, pin, v);
    do_op(ADD_ACC);
    do_op(PWR_DOWN);
    do_op(ADD_ACC);          // write while OFF -> must be ignored
    do_op(WR_CTX);           // (also ignored)
    do_op(PWR_UP);
    do_op(ADD_ACC);
  endtask

  task body();
    logic [7:0] corners[4] = '{8'h00, 8'hFF, 8'hA5, 8'h5A};
    foreach (corners[i]) power_cycle_with(1, corners[i]);   // close coverage holes
    repeat (8)           power_cycle_with(0, 0);            // then random data
  endtask
endclass

// ------------------------------------------------------------
// Tests
// ------------------------------------------------------------
class pg_base_test extends uvm_test;
  `uvm_component_utils(pg_base_test)
  pg_env env;
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  function void build_phase(uvm_phase phase);
    env = pg_env::type_id::create("env", this);
  endfunction
  function void report_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    if (rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL) == 0)
      `uvm_info("TEST", "*** TEST PASSED ***", UVM_NONE)
    else
      `uvm_info("TEST", "*** TEST FAILED ***", UVM_NONE)
  endfunction
endclass

class pg_random_test extends pg_base_test;
  `uvm_component_utils(pg_random_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  task run_phase(uvm_phase phase);
    pg_random_seq       rs = pg_random_seq::type_id::create("rs");
    pg_power_stress_seq ps = pg_power_stress_seq::type_id::create("ps");
    phase.raise_objection(this);
    ps.start(env.agt.sqr);
    if (!rs.randomize()) `uvm_error("RAND", "seq randomize failed")
    rs.start(env.agt.sqr);
    #100;
    phase.drop_objection(this);
  endtask
endclass

class pg_power_stress_test extends pg_base_test;
  `uvm_component_utils(pg_power_stress_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  task run_phase(uvm_phase phase);
    pg_power_stress_seq ps = pg_power_stress_seq::type_id::create("ps");
    phase.raise_objection(this);
    ps.start(env.agt.sqr);
    #100;
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------------------------
// Top
// ------------------------------------------------------------
module tb_top;
  logic clk = 0;
  always #5 clk = ~clk;

  pg_if vif (clk);

  pg_top dut (.clk(clk), .rst_n(vif.rst_n),
              .pwr_down_req(vif.pwr_down_req), .pwr_up_req(vif.pwr_up_req),
              .wr_ctx(vif.wr_ctx), .wr_acc(vif.wr_acc), .wdata(vif.wdata),
              .dout_iso(vif.dout_iso), .dvalid_iso(vif.dvalid_iso),
              .pmu_state(vif.pmu_state));

  // white-box probes
  assign vif.vdd_on = dut.vdd_on;
  assign vif.iso_en = dut.iso_en;
  assign vif.ctx    = dut.ctx;
  assign vif.acc    = dut.acc;

  // power-intent assertions travel with the TB (same as Example 2)
  a_iso_when_off: assert property (@(posedge clk) disable iff (!vif.rst_n)
      !dut.vdd_on |-> dut.iso_en) else `uvm_error("SVA", "domain off without isolation")
  a_save_clk_off: assert property (@(posedge clk) disable iff (!vif.rst_n)
      (dut.save || dut.restore) |-> !dut.clk_en) else `uvm_error("SVA", "save/restore with clock on")

  initial begin
    vif.rst_n = 0;
    repeat (3) @(negedge clk);
    vif.rst_n = 1;
  end

  initial begin
    uvm_config_db#(virtual pg_if)::set(null, "*", "vif", vif);
    $dumpfile("dump.vcd"); $dumpvars(0, tb_top);
    run_test("pg_random_test");
  end
endmodule
