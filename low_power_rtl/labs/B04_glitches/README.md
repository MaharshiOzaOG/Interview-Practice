# Lab B04 · Glitch power: XOR chain vs XOR tree

**Notes:** [04 · Power basics](../../04_Power_Basics_Dynamic_Leakage.md), section 4

Compute the parity of 8 bits (`p = i0 ^ i1 ^ ... ^ i7`). Every XOR gate has a **1 ns delay**.

```
 CHAIN (given in tb.sv): 7 gates deep          TREE (you build): 3 gates deep
 i0,i1─(^)─n0                                   i0,i1─(^)─n0 ─┐
       i2──(^)─n1                               i2,i3─(^)─n1 ─(^)─n4 ─┐
           i3──(^)─n2                           i4,i5─(^)─n2 ─┐       (^)─n6 = p
               ... ──(^)─n6 = p                 i6,i7─(^)─n3 ─(^)─n5 ─┘
```
All 8 inputs change **at the same moment**. In the chain, the signals reach each gate at different times, so the output flips several times before settling. Every extra flip is a **glitch**: real power, no useful work. In the tree, all paths are the same length, so the output flips at most once.

The gate is given to you (`xor2_d` in `tb.sv`): an XOR with a 1 ns delay. You only connect gates.

---

## Build it step by step (`starter.sv`)

### Step 1 · Level 1: four gates on the inputs
```systemverilog
xor2_d g0 (.a(i[0]), .b(i[1]), .y(n[0]));
xor2_d g1 (.a(i[2]), .b(i[3]), .y(n[1]));
// g2 → n[2] from i[4], i[5]      g3 → n[3] from i[6], i[7]
```
### Step 2 · Level 2: two gates
> `n[4] = n[0] ^ n[1]`,  `n[5] = n[2] ^ n[3]`
### Step 3 · Level 3: one gate, and the output
> `n[6] = n[4] ^ n[5]`, then `assign p = n[6];`

---

## Run
```bash
./run.sh B04
```
## What you should see
```
  500 new input values; the output really needed to change 243 times
                        output flips   all-net flips
  chain (given)       :     1743          3006
  tree  (yours)       :      243          1081
  glitches on the output: chain 1500, tree 0
```

## Check yourself
1. Why does the tree have zero glitches here? (all paths to the output have equal delay)
2. A ripple-carry adder is a chain too. Why does a multiplier glitch even more?
3. Put a flop after `p`. How often can the flop output change per clock? Does that remove the glitch power **before** the flop?

## Try next
- **V1.** Make it 16 bits. How much worse does the chain get?
