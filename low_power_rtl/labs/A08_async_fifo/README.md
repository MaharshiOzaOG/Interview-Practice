# Lab A08 · Asynchronous FIFO (8 entries)

**Notes:** [03 · CDC basics](../../03_CDC_Basics.md), section 6

A writer on `wclk` and a reader on `rclk` (unrelated clocks) share an 8-entry memory.
This is the most common CDC interview question. It looks big, but it's just **5 small pieces**.

```
 WRITE SIDE (wclk)                                   READ SIDE (rclk)
 wdata ──► mem[ wptr ] ──────────────────────────────► rdata = mem[ rptr ]
 wptr  (binary + gray) ── wgray ──► 2 flops ──► compare → rempty
 wfull ◄── compare ◄── 2 flops ◄── rgray ── rptr (binary + gray)
```

## Three ideas to know first

**1 · Pointers have one EXTRA bit.** 8 entries need 3 address bits; we use **4**. The extra top bit counts laps.
```
 write ptr 0011, read ptr 0011 → same position, same lap         → EMPTY
 write ptr 1011, read ptr 0011 → same position, writer 1 lap ahead → FULL
```
**2 · Pointers cross clocks in Gray code**, where only 1 bit changes per step. So the 2-flop sync gives the old or the new pointer, never a mix.
```
 gray = bin ^ (bin >> 1)
 bin : 000 001 010 011 100 101 110 111
 gray: 000 001 011 010 110 111 101 100
```
**3 · In Gray code, "full" = top 2 bits inverted, the rest equal** (not just the top bit). Just remember this rule.

---

## Build it step by step (`starter.sv`)

### Step 1 · Write pointer (wclk)
```systemverilog
assign wbin_next  = wbin + (winc & ~wfull);        // move only if writing and not full
assign wgray_next = wbin_next ^ (wbin_next >> 1);  // binary → gray
// flop: wbin <= wbin_next; wgray <= wgray_next;   (reset to 0)
```
### Step 2 · Write the memory
```systemverilog
always_ff @(posedge wclk)
  if (winc & ~wfull) mem[wbin[2:0]] <= wdata;     // low 3 bits = address
```
### Step 3 · Read pointer (rclk)
Same as Step 1 with `r` instead of `w` and `rempty` instead of `wfull`. Then:
```systemverilog
assign rdata = mem[rbin[2:0]];
```
### Step 4 · Synchronizers (two flops each)
- `wgray` → into `rclk` → `wgray_sync`
- `rgray` → into `wclk` → `rgray_sync`

### Step 5 · Flags (registered)
```systemverilog
rempty <= (rgray_next == wgray_sync);                                  // on rclk, reset to 1
wfull  <= (wgray_next == {~rgray_sync[3:2], rgray_sync[1:0]});         // on wclk, reset to 0
```

---

## Run
```bash
./run.sh A08
```
## What you should see
```
  writer: wrote 40 values, saw FULL on 30 cycles
  reader: read  40 values, all in the right order
```
The writer is faster than the reader, so the FIFO **fills up** and FULL is tested many times.

## Check yourself
1. Depth 16: how many pointer bits?
2. Why Gray code and not binary for the pointers that cross?
3. The FIFO says "full" one cycle after the reader freed a slot. Bug? (No: it's **pessimistic** but safe.)
4. Why must the depth be a power of 2?

## Try next
- **V1.** Add `almost_full` (≤ 2 free slots).
- **V2.** Make the depth a parameter.
