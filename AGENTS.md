# AGENTS.md — CHIPUS Mini-SoC hand-off

> Portable repository context for coding agents. Last update: **2026-10-05**.

## Mission and authoritative direction

CHIPUS is a 32-bit RISC-V Mini-SoC targeting `sky130A`, initially with
`sky130_fd_sc_hd`, on-chip SRAM, UART, System Timer, GPIO and an ADC digital
interface. Croc/CVE2 remains the primary CPU candidate; Ibex is the reference and
fallback. The system interconnect, final SRAM implementation, boot strategy and ADC
register contract are not frozen.

Qualify imported IP before integration. Record upstream URL, exact revision, license,
dependencies, command, result, warnings and limitations. Prefer wrappers over edits to
upstream RTL. Do not begin a broad AHB/APB implementation until the native Croc/OBI
path is understood.

Read before changing the project:

- `docs/README.md`;
- `docs/ip-manifest.md`;
- `docs/verification/riscv-core-test-plan.md`;
- `docs/architecture/riscv-candidate-survey.md`;
- the relevant `experiments/*/README.md` and `evidence/` files.

## Proven state

| Item | Revision/status |
| --- | --- |
| Croc | `968bab17b37e88d9200a0899cb9181e42850ec87` |
| CVE2 embedded in Croc | `53076d64c97685b1d2f5d07cd7f5cc439cf1f351` |
| Ibex | `8b8ee086aef72e0833b7f0493d9d33f1e4d3c8e2` |
| Ibex core and CHIPUS wrapper | Verilator elaboration `PASS` |
| Ibex Simple System | firmware, output and deterministic halt `SMOKE-PASS` |
| Croc smoke | compile and SRAM/JTAG/UART activity; final termination `BLOCKED` |
| Ibex physical experiment | GDSII/DRC/LVS/antenna pass; setup/electrical limits open |
| Croc physical experiment | GDSII/DRC/LVS/antenna/setup/hold pass; electrical limits open |

These physical results are `CANDIDATE`, not signoff. Detailed evidence is under
`experiments/*/evidence/`. LibreLane `runs/` directories were deleted after consuming
about 10 GiB; do not regenerate many stage-specific runs.

The previous broad learning reorganization can be recovered from commit `7e5a853`.
Commit `5fec5c8` removed it from the active tree. At this hand-off, local `main` was two
commits ahead of `origin/main`; always check `git status -sb` and
`git log --oneline -5` before relying on that statement.

## Current activity: controlled teaching detour

Before returning to Croc, the user wants to understand the flow through direct,
visible commands. The proposed teaching core is upstream PicoRV32, beginning with
`test_ez`. It is currently `UNTESTED`, has not been cloned for this activity and is not
a CHIPUS CPU candidate. Standard RISC-V has no 8-bit base ISA; PicoRV32 is a small RV32
implementation. SERV may be consulted later as a bit-serial RV32 reference.

Proceed interactively, one meaningful command at a time:

1. clone the official PicoRV32 repository and record commit/license;
2. read `README.md`, `Makefile`, `testbench_ez.v` and the RTL named by the test;
3. run `make -n test_ez` and explain the expanded commands;
4. only then run `make test_ez` and record concise evidence;
5. identify DUT, clock, reset, stimulus, pass condition and termination;
6. study a firmware example: source, toolchain, ELF/HEX, memory preload and halt;
7. synthesize the same small design directly with Yosys and inspect report/netlist;
8. last, run one reusable LibreLane flow to GDSII.

After this lab:

1. repeat the official Ibex Simple System with direct upstream commands;
2. identify its top, testbench, memory, firmware and halt mechanism;
3. return to Croc documentation/examples;
4. diagnose the blocked Croc termination;
5. map CVE2 instruction/data interfaces, OBI path, SRAM/boot and peripherals;
6. resume qualification and architecture decisions.

## Resource discipline

- Do not execute the complete learning plan without involving the user.
- Prefer direct upstream commands before adding scripts or Makefile layers.
- Use `make -n <target>` to expose unfamiliar recipes.
- Stop at the first failure and inspect it before suggesting another command.
- Reuse a single build/run directory; do not assign a LibreLane tag per stage.
- Generate VCD/FST only for a specific debugging question.
- Keep builds, waveforms, EDA databases and LibreLane runs out of Git.
- Check disk/RAM before and after heavy work (`du -sh`, `df -h`, `free -h`).
- Do not launch a full physical run to learn a frontend-only concept.
- Track small evidence: revision, command, essential output, result and limitation.

## Engineering rules

- Keep synthesizable RTL separate from testbench code.
- Preserve third-party licenses and headers.
- Search all instantiations before changing a module interface.
- Do not silently change clocks, reset polarity, bus widths or addresses.
- Keep unresolved choices isolated and explicitly marked.
- A compile is not a functional test; RTL simulation is not physical signoff.
- Never claim `PASS`, `INTEGRATED` or signoff without reproducible evidence.
- Use project status terms consistently: `UNTESTED`, `SMOKE-PASS`, `CANDIDATE`,
  `INTEGRATED`, `BLOCKED`, `REJECTED`.

For changes, report what changed, why, the command/test run, its result, what remains
unverified and every architectural assumption. External examples are references, not
project specifications.
