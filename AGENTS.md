# AGENTS.md — CHIPUS Mini-SoC hand-off

> Portable repository context for coding agents. Last update: **2026-10-06**.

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
`experiments/*/evidence/`. The previous Ibex/Croc/Counter LibreLane `runs/`
directories were deleted after consuming about 10 GiB; do not regenerate many
stage-specific runs.

The previous broad learning reorganization can be recovered from commit `7e5a853`.
Commit `5fec5c8` removed it from the active tree. At this hand-off, `main` points to
the same commit as `origin/main`, while the PicoRV32 documentation is still an
uncommitted working-tree change. Always check `git status -sb` and
`git log --oneline -5` after moving machines.

## Current activity: teaching detour completed

Before returning to Croc, the user studied the flow through direct, visible commands.
The teaching core was upstream PicoRV32, beginning with `test_ez`. Revision
`ef203c2b0a3fb793280f5114941416c425c5b461` has a didactic
`SMOKE-PASS`: upstream `test_ez`, standalone memory inference, initialized ROM
synthesis, autochecking ROM simulation and an autochecking PicoRV32 + 1 KiB unified
memory Simple System all passed. The same work was repeated in UNIC-CASS; the complete
RV32 firmware was compiled, linked, preloaded and executed until `ALL TESTS PASSED.`.
The SKY130 LibreLane flow also reached GDSII in one reusable run: setup/hold, antenna,
XOR, Magic/KLayout DRC and Netgen LVS passed, while slew, capacitance and fanout remain
open. PicoRV32 remains a teaching reference, not a CHIPUS CPU candidate. Standard
RISC-V has no 8-bit base ISA.

Completed teaching steps:

1. official repository, commit and license recorded;
2. `Makefile`, `testbench_ez.v` and core interface inspected;
3. `make -nB test_ez` expanded and `make test_ez` reproduced;
4. `hello.c` compiled to `hello.o` and symbols inspected;
5. RAM and initialized ROM recognized as `$mem_v2` by Yosys;
6. ROM and Simple System simulations passed with deterministic self-checks;
7. toolchain RV32 installed/identified inside UNIC-CASS;
8. complete upstream firmware linked and executed deterministically;
9. Yosys generic and SKY130 synthesis inspected;
10. one LibreLane tag completed RTL-to-GDSII and final checks.

The complete didactic record is in `experiments/picorv32-learning/README.md` and
`SINTESE.md`. The local `runs/picorv32-study` directory is about 1.4 GiB, ignored by
Git and regenerable. Do not create additional stage-specific runs; preserve only the
concise documented evidence and any deliberately selected screenshots.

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
- Do not rerun the complete physical flow to answer a frontend-only question.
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
