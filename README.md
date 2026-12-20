# VLSI PO2 – picoComputer CPU

## Tests (iverilog, from the `Projekat` folder)

```
iverilog -g2012 -o tests/tb.vvp tests/cpu_tb.v src/synthesis/modules/cpu.v src/synthesis/modules/alu.v src/synthesis/modules/register.v src/synthesis/modules/memory.v
vvp tests/tb.vvp          # t1: spec program      -> 8 16 7 21, halt pc=21
vvp tests/tb.vvp +t2      # indirect + STOP       -> 42 84 42 5 84 6, halt pc=16
vvp tests/tb.vvp +t4      # JSR/RTS (nested)      -> 5 10 7, halt pc=12 sp=63
vvp tests/tb.vvp +t3      # branches, MOV #c, constants (needs those implemented)
```

- Recompile (`iverilog ...`) after every change to cpu.v.
- Output: `expect:` line, then every new value of `out` (repeats are not printed), then `HALT ...` or `TIMEOUT`.
- `TIMEOUT` = the CPU never reached `S_IDLE` (state 15): stuck or ran off the program.
- Halt detection is `u_cpu.state_q == 4'd15`. Change it in the last line of `cpu_tb.v` if S_IDLE moves.

## Synthesis + board (lab PC, Windows)

1. Open Quartus's bash: `C:/"Program Files"/altera/13.1/quartus/bin/cygwin/bin/bash`
2. `cd` into the project, then `cd tooling`
3. In `tooling/makefile`, set the board you got:

   | board | SYNTH_TOP_LEVEL_MODULE | SYNTH_DEVICE_FAMILY | SYNTH_DEVICE_PART |
   |---|---|---|---|
   | DE0 | `DE0_TOP` | `CycloneIII` | `EP3C16F484C6` |
   | DE0-CV | `DE0_CV_TOP` | `CycloneV` | `5CEBA4F23C7` |

4. `./xpack/bin/make synth_all`  (map → fit → asm → sta)
5. `./xpack/bin/make synth_pgm`  (program the board over USB-Blaster)
6. After any Verilog change: steps 4–5 again. `./xpack/bin/make synth_clean` if something is stuck.

If synthesis fails:
- Read `tooling/DE0_TOP.map.rpt` (or `DE0_CV_TOP.map.rpt`): search for `Error` / `Warning`.
- Empty files `ps2.v`, `scan_codes.v`, `color_codes.v`, `vga.v` are in `tooling/config/list-src-files-synth.lst`. If Quartus complains, comment those lines out.
- `top` port names must match the wrapper: `DE0_TOP.v` was edited to `.hex(` (spec name). Check both wrappers use `.hex(`.
- Warnings to care about: "inferred latch" (missing default in `always @*`), "multiple drivers", "truncated".

## On the board

- `sw[9]` = reset (down = reset, up = run). `sw[3:0]` = value for IN.
- `led[4:0]` = `out` (low 5 bits).
- Displays: PC on the right two digits, SP on the left two.
- CPU clock ≈ 1 Hz (`clk_div`, DIVISOR = 50 000 000), so each instruction takes several seconds.
- IN reads `sw[3:0]` at the moment it executes (not blocking yet): set the switches before PC reaches the IN.
- Program = `tooling/mem_init.mif` (starts at address 8). Spec program: IN A, OUT A, ... → shows 8 16 7 21 with inputs 8, 9, 3.

## Adding an instruction (mod checklist)

1. `localparam OP_...` (opcode).
2. Decoder row: which of `instr_uses_x/y/z/c` it needs, `instr_is_valid = 1`.
   - Load chain is fixed Z → Y → X → EXEC: DECODE enters at the first used operand.
   - `instr_uses_c` = fetch word 2 into `ir_c` (FETCH steps 3–5).
3. `S_EXEC` block: `OP_...: case (step_q) ... endcase`, ending in `state_d = S_FETCH`.
4. Register contents in EXEC: MAR = X's address, A = Y, MDR = Z, `ir_c` = word 2.
5. Memory: load MAR → wait 1 step → `mem` is valid. Write: MAR + MDR loaded, then `we = 1` (data = MDR).
6. Stack: SP starts at 63, grows down, points to the first free slot (JSR: mem[SP] ← PC, SP--; RTS: SP++, PC ← mem[SP]).
7. Add a test to `tests/cpu_tb.v` (copy the `t4` block, new plusarg).

picoComputer spec notes: branch X/Y = 0000 means constant 0; branch target in word 2 (Z = 1000) or mem[Z] (Z = 0aaa); MOV #c = Z 1000, c in word 2; BEQ 0101, BGT 0110 (unsigned `>`, x > y).
