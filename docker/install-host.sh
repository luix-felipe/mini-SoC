#!/usr/bin/env bash
# Preparacao opcional do HOST Ubuntu. Nao executar dentro do container.
# Referencia: https://docs.docker.com/engine/install/ubuntu/
set -euo pipefail

if [[ "${1:-}" != --install || $# != 1 ]]; then
    printf '%s\n' \
        'Uso: bash docker/install-host.sh --install' \
        'Instala Git/Make e Docker Engine no Ubuntu 22.04/24.04 amd64.' \
        'Requer sudo, rede e aprovacao do administrador da maquina.' \
        'Nao remove instalacoes existentes nem adiciona usuarios ao grupo docker.' \
        'No Windows/WSL2, configure Docker Desktop conforme docker/README.md.'
    [[ $# == 0 || "${1:-}" == --help ]] && exit 0
    exit 2
fi

[[ ! -f /.dockerenv ]] || { echo '[ERRO] Execute no host, nao dentro do Docker.' >&2; exit 2; }
# Arquivo do sistema operacional, nao um .env do projeto.
source /etc/os-release
[[ "$ID" == ubuntu && ( "$VERSION_ID" == 22.04 || "$VERSION_ID" == 24.04 ) ]] || {
    echo '[ERRO] Use Ubuntu 22.04/24.04 ou siga a documentacao oficial para seu SO.' >&2
    exit 2
}
[[ "$(dpkg --print-architecture)" == amd64 ]] || {
    echo '[ERRO] O repasse do ambiente UNIC-CASS foi preparado para amd64.' >&2
    exit 2
}
as_root() {
    if (( EUID == 0 )); then "$@"; else sudo "$@"; fi
}
as_root apt-get update
as_root apt-get install -y git make ca-certificates curl

if command -v docker >/dev/null 2>&1; then
    echo '[INFO] Docker ja existe; sua instalacao e seus dados nao serao substituidos.'
    docker --version
    echo '[INFO] Confira acesso ao daemon com docker info, sem sudo para os scripts do projeto.'
    exit 0
fi
if grep -qi microsoft /proc/version; then
    echo '[ERRO] No WSL2, instale/inicie Docker Desktop e habilite a integracao Ubuntu.' >&2
    echo 'Veja docker/README.md. Nao instalamos um segundo daemon automaticamente.' >&2
    exit 2
fi

# Nao desinstalar pacotes de outra aplicacao para abrir espaco para o Docker.
for package in docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc; do
    if dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -qx 'install ok installed'; then
        echo "[ERRO] Pacote potencialmente conflitante: $package. Revise com o administrador." >&2
        exit 2
    fi
done

# Preserva uma configuracao Docker APT existente, se houver.
if [[ ! -e /etc/apt/sources.list.d/docker.sources && ! -e /etc/apt/sources.list.d/docker.list ]]; then
    as_root install -m 0755 -d /etc/apt/keyrings
    if [[ ! -s /etc/apt/keyrings/docker.asc ]]; then
        as_root curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
    fi
    as_root chmod a+r /etc/apt/keyrings/docker.asc
    printf '%s\n' \
        'Types: deb' \
        'URIs: https://download.docker.com/linux/ubuntu' \
        "Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}" \
        'Components: stable' \
        'Architectures: amd64' \
        'Signed-By: /etc/apt/keyrings/docker.asc' |
        as_root tee /etc/apt/sources.list.d/docker.sources >/dev/null
fi
as_root apt-get update
as_root apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
if [[ -d /run/systemd/system ]]; then
    as_root systemctl enable --now docker
fi
echo '[INFO] Docker instalado. Configure acesso ao daemon conforme docker/README.md.'
echo '[INFO] Nenhum usuario foi adicionado ao grupo docker por este script.'
