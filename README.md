# EdgeRV32 SoC

**RISC-V RTL design · RV32IM · FPGA implementation · Hardware verification**

A progression from a single-cycle RV32I core to a five-stage pipeline, an RV32M arithmetic unit, and an Artix-7 implementation. The repository includes SystemVerilog/Verilog RTL, self-checking testbenches, simulation artifacts, implementation reports and a standalone APB register slave.

| Recorded milestone | Result |
| --- | --- |
| FPGA target | AMD/Xilinx Artix-7, `xc7a12ticsg325-1L` |
| Clock constraint | 100 MHz / 10 ns |
| Routed setup slack | +0.018 ns |
| Routed hold slack | +0.041 ns |
| Top-level XSim smoke test | 0 errors, 80 busy cycles, 5 M writeback pulses |
| Estimated on-chip power | 0.074 W, medium confidence |

## Project progression

The phases below organize the implemented work by engineering dependency. They are not dated release records.

```mermaid
flowchart LR
  A["1 · RV32I baseline"] --> B["2 · Five-stage pipeline"]
  B --> C["3 · RV32M integration"]
  C --> D["4 · Verification"]
  D --> E["5 · FPGA implementation"]
  D --> F["6 · Standalone APB exercise"]
```

| Phase | Engineering advancement | Evidence |
| --- | --- | --- |
| 1 · RV32I baseline | Built the single-cycle datapath with ALU, decode, immediates, register file and memory. | `rv32i_single_cycle` and component benches |
| 2 · Pipeline | Added IF/ID/EX/MEM/WB staging, forwarding, load-use stalls and redirect flushing. | `rv32i_pipeline`, `hazard_unit`, pipeline bench |
| 3 · RV32M | Added multiply variants and iterative restoring division with signed handling and special cases. | `muldiv_unit`, `rv32im_top`, M-unit bench |
| 4 · Verification | Added directed HDL benches, XSim waveforms, Cocotb checks and a C++ Verilator harness. | `sim/`, smoke image and recorded VCD |
| 5 · FPGA implementation | Registered arithmetic paths and ran synthesis, placement and routing against a 10 ns constraint. | Routed timing/power and placed utilization reports |
| 6 · APB peripheral | Developed a standalone zero-wait-state register slave with byte strobes and error responses. | `sim/apb/` and recorded Cocotb result |

## Verification flow

```mermaid
flowchart LR
  RTL["RTL + smoke image"] --> X["Vivado XSim / HDL benches"]
  RTL --> V["Verilator / C++ harness"]
  RTL --> C["Cocotb / Python assertions"]
  X --> W["VCD and waveform plots"]
  V --> W
  X --> I["Vivado synthesis and implementation"]
  I --> R["Timing, utilization and power reports"]
```

The XSim smoke bench checks status flags and PC stability during sustained M-unit stalls. The Cocotb and C++ harnesses also check reset and PC-to-instruction checkpoints. These checks establish smoke-test behavior for the included image. They do not establish complete architectural compliance or every register result.

### Recorded simulation waveforms

The following graphs are rendered from the included XSim VCD, with a 10 ns clock period.

![Multiply and stall waveform](docs/figures/wave-multiply.svg)

![Iterative divide and writeback waveform](docs/figures/wave-divide.svg)

### Timing and resource graphs

![Placed resource utilization and setup slack](docs/figures/implementation.svg)

The resource bars use the placed utilization report. The earlier −0.308 ns setup slack is a walkthrough snapshot. The final +0.018 ns value comes from the routed report. The narrow positive margin applies to the recorded constraints.

## Walkthrough frames

These images are frames from the supplied [timing-closure video](docs/reference/timing-closure.mp4). They are presentation views of the flow. The original Vivado reports and VCD provide the recorded tool outputs.

![Verification walkthrough frame](docs/screenshots/video-05.png)

![Timing bottleneck walkthrough frame](docs/screenshots/video-15.png)

![Register staging walkthrough frame](docs/screenshots/video-25.png)

![Final results walkthrough frame](docs/screenshots/video-35.png)

## Tools and evidence

| Tool | Use |
| --- | --- |
| Vivado 2026.2 | RTL project, synthesis, placement, routing, timing and power reports |
| Vivado XSim | Behavioral simulation and VCD capture |
| Verilator | RTL compilation and C++ simulation harness |
| Cocotb | Python-based self-checking processor and APB tests |
| Python | VCD-to-SVG rendering and Cocotb tests |
| Tcl | Vivado project recreation and waveform capture |
| GTKWave | Optional VCD viewer via the Verilator Makefile |

## Standalone APB register slave

The APB exercise is separate from `rv32im_top`. It implements a SETUP/ACCESS transaction with `PREADY` asserted, byte-masked writes through `PSTRB`, and `PSLVERR` on unmapped accesses or writes to the read-only status register.

| Offset | Register | Access |
| --- | --- | --- |
| `0x00` | CTRL | Read/write |
| `0x04` | STATUS | Read-only, reset signature `0xA5` |
| `0x08` | DATA_IN | Read/write |
| `0x0C` | DATA_OUT | Read/write |

The supplied Cocotb test covers reset, read/write, byte strobes, error responses and 20 randomized write/read transactions. The supplied result XML records one test case without a failure element. See [APB result](docs/reports/cocotb-apb-results.xml) and [processor result](docs/reports/cocotb-rv32im-results.xml).

## Open-source simulation

Use a shell with Verilator, a C++ compiler and Make installed. Cocotb runs additionally require Python, Cocotb and `cocotb-config` on PATH. The commands below assume a Unix-like shell such as WSL or Linux.

```sh
cd sim/verilator
make lint
make sim
# Optional, with GTKWave installed
make wave
```

From the repository root, run the Cocotb tests independently.

```sh
make -C sim/cocotb
make -C sim/apb
```

The processor simulator reads `rv32im_smoke.hex` relative to its working directory. The simulation folders contain copies of the smoke image for this purpose. Run from the indicated directories so the image is found.

## Architecture

```mermaid
flowchart TD
    TOP[rv32im_top] --> PIPE[rv32i_pipeline]
    TOP --> MD[muldiv_unit]
    PIPE --> IF[IF: PC and instruction memory]
    PIPE --> ID[ID: control, immediate and register file]
    PIPE --> EX[EX: ALU and branch unit]
    PIPE --> MEM[MEM: load/store memory]
    PIPE --> WB[WB: result selection]
    IF --> ID --> EX --> MEM --> WB
    WB -->|register write| ID
    EX -->|redirect| IF
    MD -->|result and completion| WB
    MD -->|busy| PIPE
```

The pipeline carries valid bits and control fields through IF/ID, ID/EX, EX/MEM and MEM/WB registers. The hazard unit selects forwarding from later stages, stalls on load-use dependencies, and flushes on redirects. A writeback-to-decode bypass handles a same-cycle register write and read. The M unit has its own state machine and shares the register-file write port through a writeback mux.

| Block | Role |
| --- | --- |
| `pc_unit` | Holds or advances the PC, and selects branch, JAL and JALR targets. Reset PC defaults to zero. |
| `instr_mem` | Combinational 32-bit instruction fetch, initialized with a hex file or NOPs. |
| `control_unit`, `imm_gen` | Decode instruction control and construct I/S/B/U/J immediates. |
| `regfile` | 32 × 32-bit registers, two combinational read ports and one clocked write port. x0 reads as zero. |
| `alu`, `branch_unit` | Integer arithmetic, logic, shifts, comparisons and branch decisions. |
| `hazard_unit` | Forwarding selection, load-use stalls, redirect flushes and M-unit stall control. |
| `lsu_data_mem` | Byte-masked writes, signed/unsigned loads and alignment reporting. |
| `muldiv_unit` | Registered multiply operands/results and iterative restoring division with sign correction. |
| `rv32im_top` | Connects the pipeline and M unit, and exposes PC, fetched instruction and status outputs. |

The M state machine uses `IDLE`, `MUL_RUN`, `DIV_RUN`, `DIV_SIGN` and `DONE_ST`. Normal division takes 32 restoring steps followed by sign handling. Divide-by-zero and signed overflow have explicit paths.

## Instruction support

The base decoder covers the main RV32I arithmetic, immediate, load/store, branch, jump and upper-immediate opcode families. The ALU implements add, subtract, AND, OR, XOR, shifts and signed/unsigned comparisons.

| Family | Operations represented in the RTL |
| --- | --- |
| Integer | ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU and immediate variants |
| Upper immediate | LUI, AUIPC |
| Control flow | BEQ, BNE, BLT, BGE, BLTU, BGEU, JAL, JALR |
| Memory | LB, LH, LW, LBU, LHU, SB, SH, SW |
| M extension | MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU |

This is an RTL feature inventory. Full ISA conformance, all reserved encodings and all dependency cases have not been established by the included smoke test.

## Memory map

| Memory | Intended byte range | Default size |
| --- | --- | --- |
| Instruction | `0x0000_0000–0x0000_3FFF` | 16 KiB |
| Data | `0x1000_0000–0x1000_3FFF` | 16 KiB |

Both modules default to 4096 32-bit words. They index using the low address bits, so the stated ranges are conventions and the modules do not enforce high-bit address decoding. Data accesses use little-endian byte lanes. Misaligned halfword and word accesses assert `misaligned`; misaligned stores are suppressed.

Instruction memory initializes to `0x00000013` (NOP) and then reads `rv32im_smoke.hex` by default. Change `INIT_FILE` on `instr_mem` to use another image, and add that file to the Vivado project as a memory initialization file.

## Simulation and waveforms

The top-level smoke bench loads a short program from [rv32im_smoke.hex](EdgeRV32_SoC.srcs/sim_1/new/rv32im_smoke.hex). It checks status flags and PC stability across consecutive busy cycles, and counts busy cycles and M writeback pulses. A fresh Vivado 2026.2 behavioral run reported

```text
RV32IM_TOP FINAL: errors=0 busy_cycles=80 wb_pulses=5 stall_violations=0 final_pc=0x00000370
RV32IM_TOP FINAL PASSED!
```

The plots below are rendered from the [recorded XSim VCD](docs/waveforms/rv32im_smoke.vcd). They show behavioral simulation time, with a 10 ns clock period. The bus rows display hexadecimal values where space permits.

### Multiply and stall

![Multiply waveform](docs/figures/wave-multiply.svg)

### Iterative divide and writeback

![Divide waveform](docs/figures/wave-divide.svg)

`muldiv_busy` includes the pending flag as well as the unit's busy output. `md_start` launches an operation, `md_done` marks completion, and `md_wb_valid` selects the M result for writeback. The state row comes from the M unit.

To regenerate the SVGs from the included VCD, run `python scripts/render_waveforms.py`. To capture a new VCD, source [capture_waveform.tcl](scripts/capture_waveform.tcl) in an elaborated XSim session before advancing simulation. It writes `rv32im_smoke.vcd` in the simulator working directory.

### Testbenches

| Bench | Focus |
| --- | --- |
| `tb_alu`, `tb_imm_gen`, `tb_regfile` | Arithmetic, immediate decoding and register behavior |
| `tb_control_unit`, `tb_branch_pc` | Control signals, branch decisions and PC behavior |
| `tb_mem` | Instruction/data memory behavior |
| `tb_rv32i_sc`, `tb_rv32i_pipe` | Single-cycle and pipelined RV32I integration |
| `tb_muldiv_unit` | M-unit operations and edge cases |
| `tb_rv32im_top` | Top-level smoke program, busy/stall and status monitoring |

## FPGA implementation

![Implementation graphs](docs/figures/implementation.svg)

The resource bars use the placed utilization report. The timing comparison uses the earlier −0.308 ns value shown in the reference video and the final +0.018 ns value from the routed report. The video describes adding a register boundary to shorten the multiply/divide path. The current RTL registers multiply operands and the product, with a separate division sign stage.

| Metric | Recorded result |
| --- | --- |
| Device | `xc7a12ticsg325-1L` |
| Tool | Vivado 2026.2 |
| Clock constraint | 10.000 ns / 100 MHz |
| WNS / TNS | +0.018 ns / 0.000 ns |
| WHS / THS | +0.041 ns / 0.000 ns |
| Worst pulse-width slack | +4.500 ns |
| Placed LUTs | 1,397 / 8,000 |
| Placed registers | 940 / 16,000 |
| DSPs / block RAM tiles | 7 / 40; 0 / 20 |
| Estimated power | 0.074 W total, 0.015 W dynamic, 0.059 W static |

The power report lists medium confidence and no simulation activity file. Power is a tool estimate. The placed utilization and routed power reports may count registers differently after implementation optimization. Timing closure applies to the constraints in the recorded run.

Original reports are available for [timing](docs/reports/rv32im_top_timing_summary_routed.rpt), [utilization](docs/reports/rv32im_top_utilization_placed.rpt), and [power](docs/reports/rv32im_top_power_routed.rpt). The [video walkthrough](docs/reference/timing-closure.mp4) covers architecture, functional verification, the timing bottleneck, the register cut and final results.

## Getting started

Install Vivado with Artix-7 device support. The project was created with Vivado 2026.2. From the repository root, create a fresh project using

```powershell
vivado -mode batch -source scripts/create_project.tcl
```

Open `build/vivado/EdgeRV32_SoC.xpr`. The script refuses to overwrite an existing project. The checked-in `EdgeRV32_SoC.xpr` can also be opened directly. The generated project is the recommended portable setup.

In the Vivado GUI, select `tb_rv32im_top` as simulation top and use **Run Behavioral Simulation**. Run until the bench finishes and inspect the Tcl console. Other benches can be selected as the simulation top.

For a batch simulation, open the generated project and run these commands in the Vivado Tcl console

```tcl
launch_simulation
run all
close_sim
```

For synthesis and implementation, use `rv32im_top` as the design top and `rv32im_top.xdc` as the constraint file. Run **Synthesis**, then **Implementation**. Open the implemented design to inspect timing, utilization and power reports. The XDC defines the 10 ns clock and output loads. Board pin assignments and external I/O timing constraints need to be supplied for a physical board deployment.

## Repository layout

```text
EdgeRV32_SoC.xpr                  Vivado project
EdgeRV32_SoC.srcs/
  sources_1/new/                  RTL modules and packages
  sim_1/new/                      Testbenches and smoke image
  constrs_1/new/                  Clock and output-load constraints
docs/
  figures/                        SVG graphs and waveform views
  waveforms/                      Recorded XSim VCD
  reports/                        Vivado implementation reports
  reference/                      Timing-closure video
scripts/
  create_project.tcl              Recreates the Vivado project
  capture_waveform.tcl            Captures selected XSim signals
  render_waveforms.py             Renders the recorded VCD
```

Generated Vivado caches, run directories and simulation databases are excluded from version control. Recreate them locally from the sources.

## Scope and limitations

The current top exposes debug/status ports and internal memories. It does not include a peripheral bus, UART, GPIO, interrupts, a privileged execution environment or an operating system. The memory arrays use low address bits without range checks.

The M integration detects instructions from the exported fetch instruction and reads operands through the pipeline register-file hierarchy. This coupling needs further work and directed dependency/redirect testing before relying on it for general RV32IM programs. The top-level smoke bench checks stalls and status, and does not compare every architectural register result against a reference model. The recorded timing result does not establish functional conformance.
