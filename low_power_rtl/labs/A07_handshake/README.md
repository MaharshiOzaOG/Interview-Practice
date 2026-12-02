# Lab A07 · Sending a byte across clock domains with req/ack

**Notes:** [03 · CDC basics](../../03_CDC_Basics.md), section 5

You can't put 8 data bits through 8 separate synchronizers: some bits could arrive a cycle later than others and give a **wrong mixed value**.
Instead: **freeze** the data, and only synchronize two 1-bit signals, `req` and `ack`.

```
  SOURCE (clk_s)                          DEST (clk_d)
  data_hold ══════ held stable ═══════════► copy it when req arrives
  req  ──────────────────────► 2 flops ──► req_d
  ack_s ◄── 2 flops ◄──────────────────────── ack  (= req_d)

  req   ___/‾‾‾‾‾‾‾‾‾‾‾‾\_____________
  ack   ________/‾‾‾‾‾‾‾‾‾‾‾‾‾\________
          ①     ②       ③      ④  → ready again
```
① Source freezes the data, raises `req`. ② Dest sees `req`, copies data, raises `ack`. ③ Source sees `ack`, drops `req`. ④ Dest drops `ack`. Done.

---

## Build it step by step (`starter.sv`)

### Source side (`hs_src`)
**Step 1 · Sync `ack` into the source clock:** two flops, `ack_m <= ack; ack_s <= ack_m;`

**Step 2 · Start and end a transfer**
```systemverilog
if (send && !busy) begin        // ① start
  data_hold <= din;
  req       <= 1'b1;
end else if (ack_s) begin       // ③ dest has it → drop req
  req       <= 1'b0;
end
```
**Step 3 · Busy:** we're busy while `req` is up **or** the dest hasn't dropped `ack` yet:
```systemverilog
assign busy = req | ack_s;
```

### Dest side (`hs_dst`)
**Step 4 · Sync `req`, plus one delay flop for edge detect:** `req_m <= req; req_d <= req_m; req_d_q <= req_d;`

**Step 5 · On the rising edge of `req_d`: copy data, pulse `dvalid`**
```systemverilog
dvalid <= req_d & ~req_d_q;
if (req_d & ~req_d_q) dout <= data_hold;   // safe: data has been stable for 2+ cycles
```
**Step 6 · Ack follows req:** `ack <= req_d;`

---

## Run
```bash
./run.sh A07
```
## What you should see
```
  sent 0x24   received 0x24
  sent 0x81   received 0x81
  ...
```

## Check yourself
1. Why doesn't the `data_hold` bus need a synchronizer?
2. Why is `busy = req | ack_s` and not just `req`?
3. 🔋 Where does this show up in low-power design? (A power controller asks a block "may I switch you off?" and waits for the ack: Part C.)

## Try next
- **V1.** 2-phase version: each **toggle** of `req` is a new transfer (no return to zero).
