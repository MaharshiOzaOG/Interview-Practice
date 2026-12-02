# 03 · Clock domain crossing (CDC) basics

[← 02](02_Timing_Setup_Hold_Pipelining.md) · [Index](README.md) · [04 →](04_Power_Basics_Dynamic_Leakage.md)

> Why this is in a low-power list: power controllers often run on a slow, **always-on** clock, while the CPU runs on a fast clock that may be **stopped**. Power-down requests, acknowledgements, wake-up events and resets all cross between those domains.

---

## 1 · What is a clock domain?

All flops driven by the same clock (or clocks with a fixed, known relationship) are one **domain**. Timing tools check setup/hold inside a domain. Between **asynchronous** domains (unrelated clocks) there is **no** fixed timing relationship, so the tool can't check anything. **You** have to make the crossing safe.

```
    Domain A (clk_a)                       Domain B (clk_b)
   [flop]──►logic──►[flop] ────────►?────► [flop]──►logic──►[flop]
                         the crossing: data can change at ANY moment
                         relative to clk_b → setup/hold WILL be violated sometimes
```

---

## 2 · Metastability and the 2-flop synchronizer

When the input changes inside the setup/hold window, the first flop can go **metastable** (stuck halfway) and needs extra time to settle. Give it **one whole extra clock cycle** to settle before anyone uses it:

```
             Domain A │ Domain B
   [FF_a] ─── sig_a ──┼──► [FF1: meta] ──► [FF2: sync] ──► safe to use
     ▲                │        ▲              ▲
   clk_a              │      clk_b          clk_b
```
- **FF1** may go metastable. It almost always settles within one clk_b period.
- **FF2** samples FF1 one cycle later, by which time it's (almost certainly) a clean 0 or 1.
- The chance of failure drops **exponentially** with settle time. That's why 2 flops are usually enough and 3 are used at very high frequencies. (The formal measure is **MTBF**, mean time between failures. Just know that more time to settle means much bigger MTBF.)

> [!IMPORTANT]
> 🛑 **STOP 1: the three rules of a 2-FF synchronizer**
> 1. The signal must come **directly from a flop** in the source domain. No combinational logic in front: logic can **glitch**, and the other clock might catch the glitch.
> 2. **Nobody uses FF1's output** except FF2.
> 3. Use it only for **single-bit** signals (or multi-bit signals where only 1 bit changes at a time, like Gray code).

> [!TIP]
> **❓ The value after sync: is it guaranteed to be the "new" value?**
> No. It's guaranteed to be a **clean 0 or 1**, either the old or the new value, so it may arrive one cycle later than you hoped. Designs must tolerate that one-cycle uncertainty.

🧪 **Practice:** [`practice/A05_sync_2ff_edge_detect.sv`](practice/A05_sync_2ff_edge_detect.sv): 2-FF sync + a rising-edge detector in domain B.

---

## 3 · Level vs pulse: the "missed pulse" problem

A 2-FF sync is fine for a **level** that stays put for a few destination cycles. But a **1-cycle pulse from a fast domain** can fall completely between two slow clock edges:

```
 clk_a (fast)  ‾\_/‾\_/‾\_/‾\_/‾\_/‾\_/‾\_/‾
 pulse_a       ____/‾‾\____________________   (one fast cycle)
 clk_b (slow)  ‾‾‾‾\______/‾‾‾‾‾‾\______/‾‾
                         ↑ no rising edge of clk_b while the pulse was high → LOST
```

**Fix: the toggle (pulse) synchronizer.**
```
 pulse_a ─► [toggle flop] ─► 2-FF sync ─► [delay flop] ─► XOR ─► pulse_b
            flips on each      (clk_b)                    any change = 1 pulse
            pulse: a LEVEL
            change that stays
```
The pulse becomes a **level change**, and the level stays until the next pulse, so the slow clock can't miss it.
Limit: pulses must be spaced a few B-cycles apart, or two flips can cancel out.

🧪 **Practice:** [`practice/A06_toggle_pulse_sync.sv`](practice/A06_toggle_pulse_sync.sv). The testbench also runs the naive version and prints how many pulses it **missed** (about half!).

---

## 4 · Multi-bit data: why you can't just sync every bit

Suppose an 8-bit counter goes from `0111` to `1000` (4 bits change). Each bit goes through its own 2-FF synchronizer. Each bit might be caught **this** cycle or the **next**, independently:
```
  source:          0111  →  1000
  destination may see for one cycle:  1111, 0000, 1011, 0100, ... any mix!
```
That's a value that **never existed**. Three standard fixes:

| Method | When to use | Idea |
|---|---|---|
| **Gray code** | counters / pointers that only go +1 | only **1 bit** changes per step → old or new, never a mix |
| **Handshake (req/ack)** | occasional values (config, commands) | freeze the data, send a 1-bit `req` through a sync, receiver samples data then `ack`s |
| **Async FIFO** | a stream of data | memory + Gray pointers; full/empty flags |

---

## 5 · Handshake (4-phase req/ack)

```
          S domain                         D domain
  data ──► [hold reg] ════ data (stable) ═══════════► sample on req↑
  send ──► req  ───────────────► 2-FF ──► req_s ──┐
                                                  └─► ack
  ack_s ◄── 2-FF ◄────────────────────────────────────┘

  req   ___/‾‾‾‾‾‾‾‾‾‾‾‾\_____________
  ack   ________/‾‾‾‾‾‾‾‾‾‾‾‾‾\________
          1     2       3      4      → ready for next
```
1. S freezes data and raises `req`. 2. D sees `req` (synced), copies data, raises `ack`. 3. S sees `ack`, lowers `req`. 4. D lowers `ack`. Done.

> [!TIP]
> **❓ The data bus isn't synchronized at all. Why is that safe?**
> Because it is **held stable** for the whole time `req` is high. By the time D sees the synced `req` (≥ 2 D-clocks later), every data bit settled long ago, so there is no setup/hold problem when D samples it. Only `req` and `ack` (single bits) need synchronizers.

> [!NOTE]
> 🔋 **Power link.** This is exactly how power controllers talk to IP blocks: the controller asks "may I power you down?" (`req`), the block finishes its work and answers (`ack`). ARM's Q-channel / P-channel interfaces are this kind of handshake. Part C builds on it.

🧪 **Practice:** [`practice/A07_req_ack_handshake.sv`](practice/A07_req_ack_handshake.sv)

---

## 6 · Asynchronous FIFO (the most common CDC interview question)

```
             write domain (wclk)                  read domain (rclk)
  wdata ──► [ memory 8 x 8 ] ───────────────────────────► rdata
  winc  ──► wptr (bin+gray) ──── wgray ──► 2-FF ──► compare → rempty
  wfull ◄── compare ◄── 2-FF ◄── rgray ──── rptr (bin+gray) ◄── rinc
```

**Five ideas to remember:**
1. **Pointer has one extra bit** (4 bits for 8 entries). The low 3 bits are the address; the MSB counts "laps".
   - Same pointers (all 4 bits equal) → **empty**.
   - Same address, different MSB → writer is one lap ahead → **full**.
2. Pointers cross in **Gray code** (only 1 bit changes per increment), so the 2-FF sync is safe.
   Binary → Gray: `gray = bin ^ (bin >> 1)`.
3. **Empty** is computed in the read domain: `rgray_next == wgray_synced`.
4. **Full** is computed in the write domain: `wgray_next == {~rgray_synced[MSB:MSB-1], rgray_synced[rest]}`. (In Gray code, "one lap ahead" means the **top two** bits are inverted, not just the MSB.)
5. Flags are **pessimistic**: the synced pointer is 2 cycles old, so the FIFO may report full/empty a little too long. That's safe (no overflow, no underflow), just slightly slower.

**Gray code for 3 bits, to see that only 1 bit flips per step:**
```
bin : 000 001 010 011 100 101 110 111
gray: 000 001 011 010 110 111 101 100
```

> [!IMPORTANT]
> 🛑 **STOP 2.** Depth must be a **power of 2**. With other depths, the Gray sequence doesn't wrap cleanly with a single bit change.

🧪 **Practice:** [`practice/A08_async_fifo.sv`](practice/A08_async_fifo.sv): writer faster than reader so it hits FULL many times; every value is checked in order.

---

## 7 · Summary table

| What crosses | Use |
|---|---|
| 1-bit level (slow-changing) | 2-FF synchronizer |
| 1-bit pulse, fast → slow | toggle (pulse) synchronizer |
| 1-bit pulse, slow → fast | 2-FF + edge detect (the pulse is already ≥ 1 destination cycle) |
| multi-bit counter / pointer | Gray code + 2-FF |
| occasional multi-bit value | req/ack handshake |
| multi-bit stream | async FIFO |
| reset release | reset synchronizer (note 01, section 5.2) |

---

## ✅ Self-test

<details><summary>1. Why two flops and not one?</summary>
The first can go metastable. The second gives it a full clock period to settle before anyone uses the value.
</details>

<details><summary>2. Why no combinational logic before a synchronizer?</summary>
Logic can glitch, and the destination clock could capture the glitch as a real value. The source must be a flop.
</details>

<details><summary>3. A 4-bit binary bus goes through 4 separate 2-FF syncs. What can go wrong?</summary>
Different bits get resolved in different cycles, so the destination can see a value that never existed.
</details>

<details><summary>4. Fast domain sends 1-cycle pulses to a slow domain. Plain 2-FF is used. Bug?</summary>
Pulses can be shorter than one slow-clock period and get missed. Use a toggle synchronizer or a handshake.
</details>

<details><summary>5. In a 4-phase handshake, which signals get synchronizers?</summary>
Only <code>req</code> (into the D domain) and <code>ack</code> (into the S domain). The data is held stable, so it doesn't need one.
</details>

<details><summary>6. Async FIFO, depth 16: how many pointer bits?</summary>
5 (4 address bits + 1 wrap bit).
</details>

<details><summary>7. Why are async FIFO pointers passed in Gray code?</summary>
Only one bit changes per increment, so the synchronized value is either the old or the new pointer, never a mix.
</details>

<details><summary>8. The async FIFO says "full" one cycle after a read already freed a slot. Is that a bug?</summary>
No. It's pessimistic by design (the synced read pointer is old). It's safe and just costs a little throughput.
</details>

<details><summary>9. 🔋 Name a low-power situation that needs CDC.</summary>
A power controller on an always-on slow clock sends a power-down request to a CPU on a fast clock and waits for an acknowledge (a req/ack handshake). Also wake-up interrupts, and the reset release after power-up.
</details>
