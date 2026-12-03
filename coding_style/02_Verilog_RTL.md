# Coding Style — Verilog / SystemVerilog RTL

> **For any AI model or collaborator: follow this file when writing synthesizable RTL for me.** It stands on its own; the general habits are repeated at the top. Don't bring in another style unless this file doesn't cover the case or a tool/spec requires it.
>
> Full guide: [CODING_STYLE_FULL.md](CODING_STYLE_FULL.md) · [All sections](README.md)

**Built from:**

| Source | What it showed |
|---|---|
| Floating-Point Matrix Multiplier | FSM + datapath split, `_sel` registers |
| Transformer self-attention | same style at scale, phase banners, scratchpad |

✅ **DO** = my style, always follow. ⛔ **DON'T** = appears in my old code but must not be repeated.

<br>

---

## 0. How I think about code (the mental model)

Read this before the language sections. These habits apply everywhere.

1. **Show the data flow in comments.** I draw the path in ASCII (`monitor ----> agent ----> predictor`) right above the line that makes the connection.
2. **Model first, then compare.** Testbench = reference model (pure function, separate package) + scoreboard that compares. Simulators = a structure per hardware block.
3. **Control and data are separate.** In RTL: one FSM decides *what* happens (`*_sel` signals), and each datapath register decides *how* it changes based on its own `_sel`. In C++: one function per pipeline stage or per protocol action.
4. **Count everything, report at the end.** Matches, mismatches, hits, misses, writebacks, flushes: counters in the class, printed in a summary block at the end.
5. **Make it traceable.** A `uvm_info` / `cout` after each build/connect step and for every predicted/observed transaction, at a verbosity that can be turned off.
6. **Explain the WHY in the comment, not the what.** E.g. "`analysis_export` is already implemented in `uvm_subscriber`", "function is 0-time, so fork…join_none here".
7. **Name things after the hardware/spec terms.** `ROB`, `IQ`, `RMT`, `ARF`, `E_control`, `W_control`, `BusRdX`, `HEAD_sb`, `tag/index/blockOffset`. Don't rename spec signals into "nicer" words.
8. **Line things up in columns.** Declarations, assignments, port lists and `case` arms are aligned so the reader scans down a column.


<br>

---

## 2. Verilog / SystemVerilog RTL

### 2.1 Module header
✅ Group ports by interface with a `//----` divider and a title comment; `input wire` / `output wire`, widths from `` `define `` ranges in `common.vh`, trailing commas aligned in one column:

```verilog
module MyDesign(
//---------------------------------------------------------------------------
//System signals
  input wire reset_n                      ,
  input wire clk                          ,

//---------------------------------------------------------------------------
//Control signals
  input  wire dut_valid                   ,
  output wire dut_ready                   ,

//input SRAM interface
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_input_read_address  ,
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_input_read_data
);
```

| ✅ Naming rule | Example |
|---|---|
| Interface signals: `<source>__<dest>__<block>_<signal>` (double underscore between ends) | `dut__tb__sram_result_write_address` |
| Register behind an output: same name + `_R`, then `assign out = out_R;` | `dut__tb__sram_result_write_address_R` |
| Control selects: `<target>_sel` | `read_A_addr_sel`, `write_C_data_sel`, `A_row_count_sel` |
| Counters: `<matrix>_<row/col>_count` | `A_row_count`, `B_col_count` |
| Sizes read from SRAM: `SRAM_<M>_<ROW/COL>_size` | `SRAM_A_COL_size` |
| FSM: `current_state`, `next_state`; states `IDLE`, `S0…Sn`, `S<n>_str` for the steady/loop version, `_<phase>` suffix per phase | `S8_str_K`, `S10_V` |

### 2.2 Control path (FSM)

✅ Two always blocks:

```verilog
// -------------------- Control path ------------------------
always @(posedge clk) begin
  if(!reset_n) begin // Synchronous reset
    current_state <= IDLE;
  end else begin
    current_state <= next_state;
  end
end

always @(*) begin
  case (current_state)
    S8 : begin
            A_row_count_sel     =   2'b10;
            read_A_addr_sel     =   2'b01;
            write_C_enable_sel  =   2'b00;
            set_dut_ready       =   1'b0;
            next_state          =   S9;
         end
    // ...
  endcase
end
```

| ✅ DO | Why |
|---|---|
| **Every state assigns every `_sel` signal**, aligned in a column | no latches; each state reads like a row of a control table |
| A comment on each state parameter saying what happens there (e.g. "sending addr_0 to SRAM, data arrives next cycle") | SRAM latency is the hard part; write it down |
| Synchronous, active-low reset `if(!reset_n)` | course/tool standard I use everywhere |
| Big designs: phase banners `//-----Q-START-----` … `//-----Q-OVER-----` | 3,800-line FSMs stay navigable |

### 2.3 Datapath

✅ **One `always @(posedge clk)` per register**, titled with a comment, driven by its own `_sel` code. My select encoding:

| `_sel` | Meaning |
|---|---|
| `00` | clear / load start value |
| `01` | load new value / increment |
| `10` | hold |
| `11` | special (rewind address, load from another source) |

```verilog
//C_Write_Address_Logic
always @(posedge clk) begin
  if(!reset_n)
    dut__tb__sram_result_write_address_R <= 0;
  else begin
         if(write_C_addr_sel == 2'b00)   dut__tb__sram_result_write_address_R <= 0;
    else if(write_C_addr_sel == 2'b01)   dut__tb__sram_result_write_address_R <= dut__tb__sram_result_write_address_R + `SRAM_ADDR_WIDTH'b1;
    else                                 dut__tb__sram_result_write_address_R <= dut__tb__sram_result_write_address_R;   // 10: hold
  end
end
assign dut__tb__sram_result_write_address = dut__tb__sram_result_write_address_R;
```

| ✅ DO | ⛔ DON'T |
|---|---|
| `if / else if` chain with the conditions aligned, **ending in `else` (hold)** | chains with no final `else` |
| `<=` in clocked blocks, `=` in `always @(*)` | mixing them |
| Wrap DesignWare IP in a small `*_inst` module at the bottom of the file | instantiating DW parts directly all over |
| Debug-only helpers between `// synopsys translate_off` / `translate_on` (e.g. `$bitstoshortreal` to see a float) | debug code that reaches synthesis |
| `case` with a `default` for the FSM | `casex` on the state (no `x` in a state) |
| Reset values `0` | resetting to `'bx` (my old "can I put unknown here" question: no, use 0) |


<br>

---

## Checklist before handing me code

- [ ] Port groups, `dut__tb__` names, `_R` registers with `assign` to outputs.
- [ ] Every FSM state assigns every `_sel`; FSM `case` has a `default`.
- [ ] Every datapath `if/else if` chain ends in a hold `else`.
- [ ] Synchronous active-low reset to 0 (no `'bx`).
- [ ] Debug helpers only inside `translate_off/on`; no commented-out dead code.

