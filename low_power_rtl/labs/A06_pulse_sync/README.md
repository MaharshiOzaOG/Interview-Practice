# Lab A06 · Pulse synchronizer (fast → slow)

**Notes:** [03 · CDC basics](../../03_CDC_Basics.md), section 3

Domain A is **fast** (4 ns). It makes 1-cycle pulses. Domain B is **slow** (10 ns).
If you just put the pulse through 2 flops, the slow clock can **miss** it: the pulse is gone before the next B edge.

**The trick:** turn the pulse into a **level change** (which stays), sync the level, then turn it back into a pulse.

```
 domain A (fast)          │  domain B (slow)
                          │
 pulse_a ─► [tog_a] ──────┼──► [s1] ─► [s2] ─► [s3]
            flips on      │                │      │
            each pulse    │                └─XOR──┘──► pulse_b
```

---

## Build it step by step (`starter.sv`)

### Step 1 · Toggle flop (domain A)
> Every time `pulse_a` is 1, flip `tog_a`.
```systemverilog
else if (pulse_a) tog_a <= ~tog_a;
```

### Step 2 · Three flops in domain B
> `s1 <= tog_a; s2 <= s1; s3 <= s2;` (s1, s2 = synchronizer; s3 = one-cycle-old copy)

### Step 3 · Any change → one pulse
```systemverilog
assign pulse_b = s2 ^ s3;    // XOR: 1 only in the cycle where the level changed
```

---

## Run
```bash
./run.sh A06
```
## What you should see
```
  pulses sent          = 20
  your pulse_sync saw  = 20   (must be equal)
  naive 2-flop saw     = 9    (misses pulses: that's the bug this lab fixes)
```

## Check yourself
1. Why XOR, and not AND like in Lab A05?
2. What happens if two pulses come 1 A-cycle apart? (the two flips cancel → use a handshake, Lab A07)
3. Slow → fast direction: does a plain 2-flop + edge detect work? Why?

## Try next
- **V1.** Add a `busy_a` output so domain A knows not to send too soon.
