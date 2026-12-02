# 05 · UVM Testbench: Driver, Monitor, Scoreboard (AXI + practice problems)

> Sources: OneNote *EAXI OOO | Polymorphism* pp.1, 4, 6, 10, 16, 19, 25, 31 (handwritten), transcribed and cleaned.
> Full worked AXI OOO scoreboard on `main`: [`sv/refmodel/A_coding_to_expect/A2_axi_ooo_scoreboard`](../sv/refmodel/A_coding_to_expect/A2_axi_ooo_scoreboard/problem.md).

[← Index](README.md) · **Practice: [05b, Q067–Q076](05b_UVM_TB_Practice_067_076.md)**

---

## 1. AXI pipelined driver ("Best AXI Driver") ⭐

**Idea:** don't wait for B/R responses before taking the next item. Requests go out on one thread, responses are collected on others and matched by **ID**.

```
run_phase ─ fork ─┬─ get_and_drive_req()   → AW / W / AR
                  ├─ collect_write_rsp()   → B only
                  └─ collect_read_rsp()    → R only
```

```systemverilog
class axi_driver extends uvm_driver #(axi_txn);
  `uvm_component_utils(axi_driver)
  virtual axi_if vif;
  axi_txn outstanding_writes[int];          // key = AWID
  axi_txn outstanding_reads [int];          // key = ARID

  task run_phase(uvm_phase phase);
    fork
      get_and_drive_req();
      collect_write_rsp();
      collect_read_rsp();
    join
  endtask

  task get_and_drive_req();
    axi_txn req;
    forever begin
      seq_item_port.get_next_item(req);
      if (req.is_write) begin
        fork  drive_aw(req);  drive_w(req);  join        // AW and W in parallel
        outstanding_writes[req.awid] = req;              // ⚠ store a COPY (clone) – see note
      end else begin
        drive_ar(req);
        outstanding_reads[req.arid] = req;
      end
      seq_item_port.item_done();                         // don't wait for B / R
    end
  endtask
```

### Channel tasks
```systemverilog
  task drive_aw(axi_txn tx);
    vif.awid    <= tx.awid;    vif.awaddr  <= tx.awaddr;
    vif.awlen   <= tx.awlen;   vif.awsize  <= tx.awsize;   vif.awburst <= tx.awburst;
    vif.awvalid <= 1'b1;
    do @(posedge vif.clk); while (!vif.awready);
    vif.awvalid <= 1'b0;
  endtask

  task drive_w(axi_txn tx);                              // ⭐ take care of WSTRB here
    for (int i = 0; i <= tx.awlen; i++) begin
      vif.wdata  <= tx.wdata[i];
      vif.wstrb  <= tx.wstrb[i];
      vif.wlast  <= (i == tx.awlen);
      vif.wvalid <= 1'b1;
      do @(posedge vif.clk); while (!vif.wready);
    end
    vif.wvalid <= 1'b0;
    vif.wlast  <= 1'b0;
  endtask

  task drive_ar(axi_txn tx);
    axi_txn t1;
    $cast(t1, tx.clone());
    vif.arid <= t1.arid;  vif.araddr <= t1.araddr;  vif.arlen <= t1.arlen;
    vif.arsize <= t1.arsize;  vif.arburst <= t1.arburst;
    vif.arvalid <= 1'b1;
    do @(posedge vif.clk); while (!vif.arready);
    vif.arvalid <= 1'b0;
  endtask
```

### Response collection
```systemverilog
  task collect_write_rsp();
    axi_txn req, rsp;
    vif.bready <= 1'b1;
    forever begin
      do @(posedge vif.clk); while (!vif.bvalid);
      if (!outstanding_writes.exists(vif.bid))           // ⭐ "check empty condition"
        `uvm_error("DRV", $sformatf("B for unknown ID %0d", vif.bid))
      req = outstanding_writes[vif.bid];
      rsp = axi_txn::type_id::create("rsp");
      rsp.set_id_info(req);                              // route rsp to the right sequence
      rsp.bid   = vif.bid;
      rsp.bresp = vif.bresp;
      outstanding_writes.delete(vif.bid);
      seq_item_port.put_response(rsp);
    end
  endtask

  task collect_read_rsp();
    axi_txn req, rsp;
    int cnt;
    vif.rready <= 1'b1;
    forever begin
      do @(posedge vif.clk); while (!vif.rvalid);
      req = outstanding_reads[vif.rid];
      rsp = axi_txn::type_id::create("rsp");
      rsp.set_id_info(req);
      rsp.rid   = vif.rid;
      rsp.rdata = new[req.arlen + 1];
      cnt = 0;
      forever begin
        rsp.rdata[cnt] = vif.rdata;
        rsp.rresp      = vif.rresp;
        if (vif.rlast) break;
        cnt++;
        do @(posedge vif.clk); while (!vif.rvalid);
      end
      outstanding_reads.delete(vif.rid);
      seq_item_port.put_response(rsp);
    end
  endtask
endclass
```

**Notes from your pages**
- Store a **copy** in `outstanding_*` — the sequence may reuse/modify `req` after `item_done()`.
- `set_id_info(req)` is what lets `get_response()` in the sequence find the right response, even out of order.
- Single-threaded `get_and_drive` (wait for response before `item_done`) works but kills AXI throughput and can't test OOO.

---

## 2. AXI monitor ("AXI Best Monitor")

One thread per channel; each publishes on its own analysis port.

```systemverilog
task run_phase(uvm_phase phase);
  fork
    capture_aw();  capture_w();  capture_b();  capture_ar();  capture_r();
  join
endtask

task capture_aw();
  forever begin
    axi_txn tx;
    do @(posedge vif.clk); while (!(vif.awvalid && vif.awready));
    tx = axi_txn::type_id::create("aw");
    tx.awid = vif.awid;  tx.awaddr = vif.awaddr;  tx.awlen = vif.awlen;
    tx.awsize = vif.awsize;  tx.awburst = vif.awburst;
    aw_ap.write(tx);
  end
endtask

task capture_w();                                    // collect a whole burst
  forever begin
    axi_txn tx = axi_txn::type_id::create("w");
    int cnt = 0;
    forever begin
      do @(posedge vif.clk); while (!(vif.wvalid && vif.wready));
      tx.wdata = new[cnt + 1](tx.wdata);              // grow & keep old beats
      tx.wstrb = new[cnt + 1](tx.wstrb);
      tx.wdata[cnt] = vif.wdata;
      tx.wstrb[cnt] = vif.wstrb;
      cnt++;
      if (vif.wlast) break;                           // only breaks the inner loop
    end
    w_ap.write(tx);
  end
endtask
// capture_r(): same shape keyed on rvalid/rready/rlast, also record rid, rresp
```
> Your note: `capture_r` – "**cannot merge**" first beat and later beats into one `do…while` cleanly → handle the first beat, then loop `while (!rlast)`.

---

## 3. AXI scoreboard with reference memory

```systemverilog
`uvm_analysis_imp_decl(_aw)
`uvm_analysis_imp_decl(_w)
`uvm_analysis_imp_decl(_b)
`uvm_analysis_imp_decl(_ar)
`uvm_analysis_imp_decl(_r)

class axi_sb extends uvm_scoreboard;
  uvm_analysis_imp_aw #(axi_txn, axi_sb) aw_imp;
  uvm_analysis_imp_w  #(axi_txn, axi_sb) w_imp;
  uvm_analysis_imp_b  #(axi_txn, axi_sb) b_imp;
  uvm_analysis_imp_ar #(axi_txn, axi_sb) ar_imp;
  uvm_analysis_imp_r  #(axi_txn, axi_sb) r_imp;

  bit [31:0] RM [bit [31:0]];          // reference memory
  axi_txn aw_q[$], w_q[$];             // AW and W arrive independently → pair them in order
  axi_txn outstanding_writes[int];
  axi_txn outstanding_reads [int];
  int correct, incorrect;

  function void write_aw(axi_txn tx);  axi_txn t; $cast(t, tx.clone()); aw_q.push_back(t); process_write(); endfunction
  function void write_w (axi_txn tx);  axi_txn t; $cast(t, tx.clone()); w_q.push_back(t);  process_write(); endfunction

  function void process_write();
    while (aw_q.size() > 0 && w_q.size() > 0) begin
      axi_txn t_aw = aw_q.pop_front();
      axi_txn t_w  = w_q.pop_front();
      bit [31:0] address = t_aw.awaddr;
      outstanding_writes[t_aw.awid] = t_aw;
      foreach (t_w.wdata[i]) begin
        for (int b = 0; b < 4; b++)                     // ⭐ WSTRB-aware update
          if (t_w.wstrb[i][b]) RM[address][8*b +: 8] = t_w.wdata[i][8*b +: 8];
        if (t_aw.awburst == 2'b01)                      // INCR
          address = address + (1 << t_aw.awsize);
      end
    end
  endfunction

  function void write_b(axi_txn tx);
    if (!outstanding_writes.exists(tx.bid))  `uvm_error("SB", "B with unknown ID")
    else if (tx.bresp != 2'b00)              `uvm_error("SB", "unexpected BRESP")
    outstanding_writes.delete(tx.bid);
  endfunction

  function void write_ar(axi_txn tx);
    axi_txn t1;  $cast(t1, tx.clone());
    outstanding_reads[t1.arid] = t1;
  endfunction

  function void write_r(axi_txn tx);
    axi_txn req = outstanding_reads[tx.rid];
    bit [31:0] addr = req.araddr;
    foreach (tx.rdata[i]) begin
      if (!RM.exists(addr))              `uvm_error("SB", $sformatf("read of unwritten addr %h", addr))
      else if (RM[addr] == tx.rdata[i])  correct++;
      else                               incorrect++;
      if (req.arburst == 2'b01) addr = addr + (1 << req.arsize);
    end
    outstanding_reads.delete(tx.rid);
  endfunction
endclass
```
**Why queues for AW/W:** "we need both AW and W to update the RM" — they arrive on different channels at different times.
**Why assoc arrays by ID:** responses can come back **out of order** across IDs.

---

## 4. Other scoreboards from your notes (p.1)

### 4a. Out-of-order scoreboard by ID
```systemverilog
txn exp_by_id[int];
function void write_expected(txn t);  exp_by_id[t.id] = t;  endfunction
function void write_actual(txn t);
  if (!exp_by_id.exists(t.id)) begin `uvm_error("SB", "unexpected id") return; end
  if (!t.compare(exp_by_id[t.id])) `uvm_error("SB", "mismatch")
  exp_by_id.delete(t.id);
endfunction
```

### 4b. 2 inputs → 2 outputs
> **Very important (your boxed note): do NOT create one associative array per output. Create only 1 associative array**, keyed by ID, and look up from either output.

### 4c. Read/write request/response SB with reference model
```systemverilog
bit [31:0] RM[bit [31:0]];
bit [31:0] READ[int][int];                     // [id][beat] – expected read data
function void write_req(txn r);
  if (r.op == RD) READ[r.id][0] = RM[r.addr];
  if (r.op == WR) RM[r.addr]   = r.wdata;
endfunction
function void write_rsp(txn r);
  if (r.op == RD) begin
    if (READ[r.id][0] != r.rdata) `uvm_error("SB", "read mismatch")
    READ.delete(r.id);
  end
endfunction
```

---

## 5. Driver/monitor practice problems

### 5a. 64-bit transaction over a 32-bit bus (2 beats)
```systemverilog
// driver
task run_phase(uvm_phase phase);
  forever begin
    seq_item_port.get_next_item(tx);
    send_beat(tx.data[31:0]);
    send_beat(tx.data[63:32]);
    seq_item_port.item_done();
  end
endtask
task send_beat(bit [31:0] d);
  vif.data  <= d;
  vif.valid <= 1'b1;
  do @(posedge vif.clk); while (!vif.ready);
  vif.valid <= 1'b0;                     // optional: drop valid between beats
endtask

// monitor – rebuild the 64-bit value
forever begin
  @(posedge vif.clk iff (vif.valid && vif.ready));
  tx = txn::type_id::create("tx");
  tx.data[31:0]  = vif.data;
  @(posedge vif.clk iff (vif.valid && vif.ready));
  tx.data[63:32] = vif.data;
  ap.write(tx);
end
```

### 5b. Packet monitor: START pattern `ABCD` … payload … STOP pattern `CAFE`
```systemverilog
localparam bit [31:0] START_PAT = 32'h0000_ABCD;   // last 4 bytes seen = start marker
localparam bit [31:0] STOP_PAT  = 32'h0000_CAFE;
function bit [31:0] last4();  return {buffer[$-3], buffer[$-2], buffer[$-1], buffer[$]};  endfunction

typedef enum {IDLE, START_DETECT, CAPTURE} st_e;
st_e state = IDLE;
bit [7:0] buffer[$];

forever begin
  @(posedge vif.clk iff (vif.valid && vif.ready));
  buffer.push_back(vif.data);
  case (state)
    IDLE, START_DETECT: begin
      if (buffer.size() >= 4 && last4() == START_PAT) begin
        state  = CAPTURE;
        buffer = {};
      end
    end
    CAPTURE: begin
      if (buffer.size() >= 4 && last4() == STOP_PAT) begin
        txn tx = txn::type_id::create("tx");
        tx.payload = new[buffer.size() - 4];
        foreach (tx.payload[i]) tx.payload[i] = buffer[i];   // drop the STOP bytes
        ap.write(tx);
        buffer = {};
        state  = IDLE;
      end
    end
  endcase
end
```
> Adjust the pattern width to the bus — your notes used 4 bus beats for each marker. "Could have used `foreach`, but take care of the last 4 for payload."

### 5c. Burst monitor with `last`
```systemverilog
@(posedge vif.clk iff (vif.valid && vif.ready));
tx = txn::type_id::create("tx");
tx.addr = vif.addr;  tx.len = vif.len;
tx.data = new[tx.len];
for (int i = 0; i < tx.len; i++) begin
  if (i > 0) @(posedge vif.clk iff (vif.valid && vif.ready));
  tx.data[i] = vif.data;
  if (vif.last && i != tx.len - 1) `uvm_error("MON", "Premature Execution: early last")
end
ap.write(tx);
```

---

## 6. Pipelined request/response driver (p.25, p.31)

```systemverilog
task run_phase(uvm_phase phase);
  fork  drive_request();  collect_response();  join
endtask

task drive_request();
  forever begin
    seq_item_port.get_next_item(req);
    drive(req);
    pending[req.id] = req;                    // ⭐ remember it by ID
    seq_item_port.item_done();
  end
endtask

task collect_response();
  forever begin
    @(posedge vif.clk iff vif.rsp_valid);
    req = pending[vif.rsp_id];
    rsp = txn::type_id::create("rsp");        // "we need to create it"
    rsp.set_id_info(req);                     // "this will set the id of that req"
    rsp.data = vif.rsp_data;
    pending.delete(req.id);
    seq_item_port.put_response(rsp);
  end
endtask
```
Your question on the page: **"What if the rsp is out of order, or will complete later?"** → that's exactly why it is keyed by ID and collected on a separate thread; the sequence must call `get_response(rsp, req.get_transaction_id())` (or use `use_response_handler`).
