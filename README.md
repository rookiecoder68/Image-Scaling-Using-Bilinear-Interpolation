# IChip'26 Bilinear Interpolation (Verilog)

Small project for image scaling using bilinear interpolation in Verilog.

## Files
- `Bilinear_int.v` — top module with scaling FSM and output write logic.
- `tb.v` — testbench for simulation.
- `script.py` — generate `input.hex` and view `output.hex`.

## Quick usage
1. Generate test input:
   `python3 script.py --generate`
2. Run simulation (example with Icarus Verilog):
   `iverilog -o mysim tb.v Bilinear_int.v && vvp mysim`
3. View output:
   `python3 script.py --view`
