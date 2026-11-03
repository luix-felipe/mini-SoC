#!/usr/bin/env bash
# Obtem somente as duas referencias utilizadas pelo firmware e CPU do laboratorio.
# Nao copia IP para rtl/ nem altera clones ja existentes.
set -euo pipefail
if [[ $# != 0 ]]; then
    echo 'Uso: bash docker/prepare-workspace.sh'
    [[ $# == 1 && "$1" == --help ]] && exit 0
    exit 2
fi
command -v git >/dev/null || { echo '[ERRO] Git ausente no host.' >&2; exit 127; }
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
workspace="$(cd -- "$script_dir/../.." && pwd)"

clone_reference() {
    local target="$1" url="$2" revision="$3"
    if [[ -e "$target" ]]; then
        [[ -d "$target/.git" || -f "$target/.git" ]] || {
            echo "[ERRO] Caminho ocupado por algo que nao e clone Git: $target" >&2; exit 2;
        }
        [[ "$(git -C "$target" rev-parse HEAD)" == "$revision" ]] || {
            echo "[ERRO] Clone existente em outra revisao: $target" >&2
            echo "Revisao esperada: $revision. Nenhum checkout/reset foi feito." >&2
            exit 2
        }
        echo "[INFO] Referencia ja presente: $target ($revision)"
        return
    fi
    mkdir -p -- "$(dirname -- "$target")"
    git clone --no-checkout "$url" "$target"
    git -C "$target" checkout --detach "$revision"
    echo "[INFO] Fonte obtida: $target ($revision). Isso nao e uma qualificacao do IP."
}

clone_reference "$workspace/ip-candidates/riscv/picorv32" \
    https://github.com/YosysHQ/picorv32.git ef203c2b0a3fb793280f5114941416c425c5b461
clone_reference "$workspace/ip-candidates/socs/nox" \
    https://github.com/aignacio/nox.git bb724edabec71ce1db125da53c98c1deed7e8a08
