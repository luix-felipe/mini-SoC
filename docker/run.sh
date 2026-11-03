#!/usr/bin/env bash
# Abre o ambiente de terminal ou executa um comando, sem portas de rede/GUI expostas.
# Fontes ficam no host; --rm remove somente o container efemero, nao a imagem.
set -euo pipefail
if [[ "${1:-}" == --help ]]; then
    printf '%s\n' 'Uso: bash docker/run.sh [--gui] [comando argumentos...]' \
        'Sem comando: abre Bash. Exemplo: bash docker/run.sh bash docker/check.sh' \
        '--gui usa o DISPLAY/X11 ja configurado no host; nao altera permissoes do servidor.' \
        'Variavel opcional: CHIPUS_IMAGE (mesmo valor usado em docker/build.sh).'
    exit 0
fi
gui=0
if [[ "${1:-}" == --gui ]]; then gui=1; shift; fi
command -v docker >/dev/null || { echo '[ERRO] Docker ausente; veja docker/README.md.' >&2; exit 127; }
docker info >/dev/null || { echo '[ERRO] Daemon Docker indisponivel ou sem permissao.' >&2; exit 2; }
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
workspace="$(cd -- "$script_dir/../.." && pwd)"
image="${CHIPUS_IMAGE:-chipus/unic-cass-tools:1.1.0-riscv}"
docker image inspect "$image" >/dev/null 2>&1 || {
    echo "[ERRO] Imagem ausente: $image. Execute bash docker/build.sh no host." >&2
    exit 2
}

# Usar o UID/GID do host evita que os produtos compartilhados sejam criados por root.
options=(run --rm --entrypoint /bin/bash
    --user "$(id -u):$(id -g)"
    -e PDK=sky130A -e PDK_ROOT=/opt/pdks
    --mount "type=bind,source=$workspace,target=/home/designer/shared/chipus-soc"
    --workdir /home/designer/shared/chipus-soc/mini-SoC)
if (( gui )); then
    [[ -n "${DISPLAY:-}" ]] || { echo '[ERRO] DISPLAY ausente no host; veja docker/README.md.' >&2; exit 2; }
    options+=(-e "DISPLAY=$DISPLAY")
    case "$DISPLAY" in
        :*|unix:*)
            [[ -d /tmp/.X11-unix ]] || { echo '[ERRO] Socket X11 local ausente.' >&2; exit 2; }
            options+=(--mount type=bind,source=/tmp/.X11-unix,target=/tmp/.X11-unix,readonly)
            ;;
    esac
    authority="${XAUTHORITY:-${HOME}/.Xauthority}"
    if [[ -f "$authority" ]]; then
        options+=(--mount "type=bind,source=$authority,target=/tmp/chipus.Xauthority,readonly"
            -e XAUTHORITY=/tmp/chipus.Xauthority)
    fi
fi
if [[ -t 0 && -t 1 ]]; then options+=(-it); fi
if (( $# == 0 )); then
    exec docker "${options[@]}" "$image" -l
else
    # O comando permanece uma lista de argumentos; nao e montado com eval.
    exec docker "${options[@]}" "$image" -lc 'exec "$@"' bash "$@"
fi
