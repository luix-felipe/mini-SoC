# Instalação do ambiente CHIPUS do zero

Pacote de repasse para Ubuntu/WSL2 **amd64**, preparado em 2026-11-03.
Estes scripts são locais ao projeto; a base EDA é o UNIC-CASS upstream.
Não instalam automaticamente um SoC nem executam síntese/P&R.

## 1. O que fica em cada lugar

| Camada | Conteúdo |
| --- | --- |
| Host Linux/WSL2 | Git, Make, Docker e fontes do projeto. |
| Imagem base | `isaiassh/unic-cass-tools:1.1.0`: ferramentas EDA e PDKs. |
| Imagem derivada | `chipus/unic-cass-tools:1.1.0-riscv`: base + GCC/binutils RISC-V. |
| Pasta compartilhada | Fontes e `build/`; sobrevivem ao fechamento do container. |

Para este projeto selecionamos `PDK=sky130A` e `PDK_ROOT=/opt/pdks`.
A Liberty inicial é `sky130_fd_sc_hd__tt_025C_1v80.lib`.
O PDK vem da imagem, não de uma instalação separada no host. A existência dos
arquivos não significa que DRC/LVS/timing ou a SRAM estejam qualificados.

## 2. Preparar Docker no computador

Escolha **um** caminho. Não instale dois daemons Docker no mesmo WSL por acidente.

### Windows + WSL2

Siga as instruções oficiais de [WSL](https://learn.microsoft.com/windows/wsl/install)
e [Docker Desktop](https://docs.docker.com/desktop/setup/install/windows-install/).
Instale Ubuntu, use containers Linux e habilite a integração do Docker Desktop
com essa distribuição. A instalação do Windows/virtualização exige intervenção
do usuário; não é automatizada por estes scripts Bash.

Dentro do Ubuntu/WSL, instale os utilitários para obter o projeto:

```bash
sudo apt-get update
sudo apt-get install -y git make ca-certificates curl
```

Inicie Docker Desktop e confirme **nesse mesmo terminal WSL**:

```bash
docker info
```

Se falhar, corrija a integração/permissão antes de continuar. Ter `docker` no PATH
não comprova acesso ao daemon. Não execute os scripts do projeto com `sudo` para
contornar isso: os produtos devem pertencer ao usuário normal.

### Ubuntu Linux nativo

Para obter o projeto inicialmente, instale Git se necessário:

```bash
sudo apt-get update
sudo apt-get install -y git
```

Depois de clonar o projeto na próxima seção, pode usar:

```bash
bash docker/install-host.sh --install
```

O script segue o [repositório APT oficial do Docker](https://docs.docker.com/engine/install/ubuntu/).
É limitado a Ubuntu 22.04/24.04 amd64; pede sudo para pacotes/configuração do sistema
e habilita/inicia o serviço se systemd estiver disponível. Se Docker já existir,
não o substitui. Se encontrar pacotes conflitantes, para para revisão, sem removê-los.
Não apaga imagens, volumes, configurações pessoais ou dados de containers.

O script **não adiciona usuários ao grupo docker**. Esse grupo concede privilégios
equivalentes a root. Se autorizado pela política da empresa, siga a
[pós-instalação oficial](https://docs.docker.com/engine/install/linux-postinstall/)
e reabra a sessão; caso contrário, peça ao administrador uma configuração adequada.
Prossiga somente quando `docker info` funcionar no usuário normal.

## 3. Obter o projeto e suas duas referências necessárias

Use o sistema de arquivos Linux, por exemplo uma pasta `chipus-soc` criada
no diretório de trabalho do colega. Não é necessário reproduzir o caminho do Luiz.

```bash
mkdir -p chipus-soc
cd chipus-soc
git clone --branch main https://github.com/luix-felipe/mini-SoC.git mini-SoC
cd mini-SoC
```

Todos os comandos seguintes partem de `mini-SoC`, **no host**, não dentro do Docker.

```bash
bash docker/prepare-workspace.sh
```

Esse script busca as fontes upstream nas revisões registradas pelo laboratório:

- PicoRV32: `ef203c2b0a3fb793280f5114941416c425c5b461`;
- NoX: `bb724edabec71ce1db125da53c98c1deed7e8a08`.

A estrutura resultante é:

```text
chipus-soc/
├── mini-SoC/
└── ip-candidates/
    ├── riscv/picorv32/
    └── socs/nox/
```

NoX fornece os conversores do firmware; não seleciona outro processador para o
CHIPUS. Não baixamos Croc, Ibex, Caravel ou suas dependências, que não são necessários
para este repasse. Se um clone já existir em outra revisão, o script para sem
fazer checkout/reset. Preserve modificações locais; não apague clones para resolver
um aviso. O script não altera arquivos existentes, mesmo na revisão esperada.

## 4. Construir a imagem permanente

Confirme espaço disponível com `df -h .` e recursos de memória com `free -h`.
O primeiro download da imagem EDA/PDKs pode ser grande; não há tamanho fixo garantido.

```bash
bash docker/build.sh
```

O Docker baixa a base 1.1.0 se necessário e executa o Dockerfile deste diretório,
que acrescenta `gcc-riscv64-unknown-elf` e `binutils-riscv64-unknown-elf` via APT.
Não é necessário reinstalá-los a cada sessão: ficam na imagem derivada.
Não construímos todo o Dockerfile upstream de dezenas de ferramentas do zero.

A tag da base está fixada, mas não há digest nem versões APT congeladas: esta receita
reproduz o arranjo do ambiente, não promete identidade binária de builds futuros.
Registre versões e digest ao validar a máquina do colega.
Para outro nome de imagem, defina `CHIPUS_IMAGE` igualmente no build e no run.

## 5. Abrir e conferir

```bash
bash docker/run.sh bash docker/check.sh
```

É um diagnóstico dentro da imagem: lista ferramentas e confere a Liberty SKY130 HD.
Saída zero significa disponibilidade desses itens, não aprovação funcional do SoC.
Um `[AUSENTE]` deve ser investigado antes de declarar o ambiente completo.

Para abrir uma sessão interativa:

```bash
bash docker/run.sh
```

Você entra em `/home/designer/shared/chipus-soc/mini-SoC`. Os produtos ficam em
`build/` no host, com seu UID/GID. O script não lê `.env`, não publica portas,
não usa modo privileged e não monta o socket Docker. O diretório do workspace
é compartilhado para escrita; execute somente comandos/código confiáveis.
`exit` fecha a sessão. O container é removido, **a imagem e as fontes permanecem**.

Para usar o LibreLane com o PDK incluído na imagem, dentro da sessão:

```bash
bash docker/librelane-local.sh --version
```

Esse launcher substitui o caminho particular `/home/designer/shared/bin/librelane-local`.
Não execute um fluxo físico só para testar a instalação.

## 6. Interfaces gráficas: configuração opcional

O ambiente padrão é de terminal. Para Xschem/Magic/KLayout, configure primeiro
o servidor gráfico do host (Linux X11, WSLg com X11 ou servidor X autenticado).
Depois, no host:

```bash
bash docker/run.sh --gui
```

O script encaminha DISPLAY e, quando disponíveis, socket X11 e Xauthority somente
para leitura. Não instala servidor X, não executa `xhost +` e não abre permissões
globais. DISPLAY TCP exige que o endereço já seja acessível pelo container;
`localhost` do container não é o host. A GUI depende da máquina e não foi
validada pelo diagnóstico de terminal.

## 7. Validar o projeto separadamente

O SoC integrado usa o banco de registradores gerado pelo PeakRDL. No host
Ubuntu/WSL, instale `python3` e `python3-venv` caso estejam ausentes, então
prepare o gerador a partir da raiz do projeto:

```bash
make setup-peakrdl
make gen-adc-regbank
```

Os arquivos gerados ficam na pasta compartilhada. Com o ambiente preparado,
os alvos podem ser executados no contêiner:

```bash
bash docker/run.sh make test-all
bash docker/run.sh make synth
```

O primeiro executa a regressão funcional e o segundo a síntese com as duas
blackboxes no SKY130. Os alvos e as instruções de inspeção estão em
[docs/commands.md](../docs/commands.md). A reconstrução forçada do banco
deve usar o ambiente Python em que o PeakRDL foi instalado.

Não são instalados pyUVM/cocotb: a DV ampliada pertence ao ambiente do João.
Os scripts não executam firmware, simulações, síntese ou P&R por conta própria.
Em 2026-11-03 o pacote foi preparado com checagens estáticas/mocks, sem reinstalar
o host, baixar imagens ou clonar dependências reais nesta entrega. A instalação
do zero e a GUI permanecem a validar na máquina do colega.

Referências: [UNIC-CASS upstream](https://github.com/unic-cass/uniccass-icdesign-tools),
[PicoRV32](https://github.com/YosysHQ/picorv32) e [NoX](https://github.com/aignacio/nox).
