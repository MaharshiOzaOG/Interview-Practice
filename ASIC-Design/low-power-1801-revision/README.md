# Low-power design with IEEE 1801: two-day revision

Open **`index.html`** in a browser. Inside:

- the lab decoded, with a 60-second answer
- concepts
- inside each low-power cell, with tested Verilog
- UPF how-tos
- Conformal Low Power, the tool flow, the gritty rules and CLP messages
- interview Q&A and a memory sheet

`verilog/` holds the small models used on the page. Every one was run in Icarus Verilog. For example:

```bash
cd verilog && iverilog -g2005 -o sim lp_mini.v && vvp sim
```
