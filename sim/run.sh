#!/usr/bin/env bash
# Runtime da simulação, chamado pelas receitas de sim/Makefile.
# pipefail garante que tee não transforme um FAIL do vvp em sucesso.
set -euo pipefail

if (( $# < 2 )); then
    echo "Uso: bash sim/run.sh <memory|wrapper|system|system-wrapper|adc-model> <arquivo.vvp> [plusargs]" >&2
    exit 2
fi
simulation_name="$1"
simulation_program="$2"
# Retira o nome e o arquivo .vvp. Os argumentos restantes, como +vcd,
# seguem para o simulador por meio de "$@".
shift 2
case "$simulation_name" in
    wrapper|system-wrapper) ;;
    memory|system|adc-model) ;;
    *) echo "[ERRO] Teste desconhecido: $simulation_name" >&2; exit 2 ;;
esac

mkdir -p build/logs
"${VVP:-vvp}" -N "$simulation_program" "$@" 2>&1 |
    tee "build/logs/${simulation_name}.log"
