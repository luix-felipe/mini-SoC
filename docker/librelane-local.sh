#!/usr/bin/env bash
# Mesmo launcher local usado no workspace anterior, agora sem caminho de maquina.
# Usa o PDK distribuido com a imagem, sem baixar outro PDK via Volare.
set -euo pipefail
exec librelane --manual-pdk --pdk-root "${PDK_ROOT:-/opt/pdks}" \
    --pdk "${PDK:-sky130A}" "$@"
