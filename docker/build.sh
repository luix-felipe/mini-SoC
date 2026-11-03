#!/usr/bin/env bash
# Baixa a base UNIC-CASS pelo Dockerfile e acrescenta o compilador RISC-V.
# Executar no HOST; nao instala ferramentas EDA diretamente no Ubuntu do usuario.
set -euo pipefail
if [[ $# != 0 ]]; then
    echo 'Uso: bash docker/build.sh (opcional: CHIPUS_IMAGE=nome:tag)'
    [[ $# == 1 && "$1" == --help ]] && exit 0
    exit 2
fi
command -v docker >/dev/null || { echo '[ERRO] Docker ausente; veja docker/README.md.' >&2; exit 127; }
docker info >/dev/null || { echo '[ERRO] Daemon Docker indisponivel ou sem permissao.' >&2; exit 2; }
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
image="${CHIPUS_IMAGE:-chipus/unic-cass-tools:1.1.0-riscv}"
echo "[INFO] Construindo $image. O primeiro download pode ser grande."
docker build --tag "$image" --file "$script_dir/Dockerfile" "$script_dir"
