#!/usr/bin/env bash
# Diagnostico de disponibilidade, nao teste funcional, sintese nem qualificacao PDK.
# Executar DENTRO da imagem: bash docker/run.sh bash docker/check.sh.
set -uo pipefail
if (( $# != 0 )); then
    echo 'Uso: bash docker/check.sh (dentro do container)'
    [[ $# == 1 && "$1" == --help ]] && exit 0
    exit 2
fi
status=0
for tool in make python3 riscv64-unknown-elf-gcc riscv64-unknown-elf-objcopy \
    riscv64-unknown-elf-objdump riscv64-unknown-elf-nm iverilog vvp verilator yosys openroad \
    magic netgen ngspice xschem klayout librelane; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf '[OK] %-28s %s\n' "$tool" "$(command -v "$tool")"
    else
        printf '[AUSENTE] %s\n' "$tool" >&2
        status=1
    fi
done
printf '[INFO] PDK=%s PDK_ROOT=%s\n' "${PDK:-nao definido}" "${PDK_ROOT:-nao definido}"
library="${PDK_ROOT:-/opt/pdks}/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
if [[ -r "$library" ]]; then
    echo "[OK] Liberty SKY130 HD legivel: $library"
else
    echo "[AUSENTE] Liberty SKY130 HD: $library" >&2
    status=1
fi
echo '[INFO] Para o PDK instalado, use bash docker/librelane-local.sh --version.'
echo '[INFO] Nenhum perfil Nix ou .env particular de outra maquina foi copiado.'
if (( status == 0 )); then
    echo '[OK] Ferramentas e Liberty encontradas. Isso nao comprova simulacao ou signoff.'
fi
exit "$status"
