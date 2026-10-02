# Interface de qualificacao: cada alvo nomeia um teste reproduzivel.
# Uma receita Make e composta pelas linhas iniciadas por TAB abaixo do alvo.
# ?= permite substituir imagem e caminhos na chamada de make.
IMAGE ?= isaiassh/unic-cass-tools:1.1.0
WORKSPACE_ROOT ?= $(abspath ../../..)
IBEX_DIR ?= $(WORKSPACE_ROOT)/ip-candidates/riscv/ibex
CROC_DIR ?= $(WORKSPACE_ROOT)/ip-candidates/riscv/croc
MINISOC_ROOT ?= $(abspath ../..)
IBEX_WRAPPER ?= $(MINISOC_ROOT)/sourcecode/rtl/chipus_ibex_wrapper.sv

# PHONY impede que um arquivo chamado ibex-core, por exemplo, cancele a receita.
.PHONY: check-clones ibex-core ibex-wrapper ibex-smoke croc-smoke chipus-soc-smoke

# Pre-condicao isolada para confirmar os dois clones externos.
check-clones:
	@test -d "$(IBEX_DIR)/.git" || { echo "Clone do Ibex ausente: $(IBEX_DIR)"; exit 1; }
	@test -d "$(CROC_DIR)/.git" || { echo "Clone do Croc ausente: $(CROC_DIR)"; exit 1; }

# Elabora o ibex_top oficial; usa Docker quando disponivel.
ibex-core:
	@test -d "$(IBEX_DIR)/.git" || { echo "Clone do Ibex ausente: $(IBEX_DIR)"; exit 1; }
	@if command -v docker >/dev/null 2>&1; then \
		docker run --rm --entrypoint bash \
			-v "$(IBEX_DIR):/src/ibex:ro" \
			-v "$(CURDIR)/scripts:/qualification:ro" \
			"$(IMAGE)" -lc /qualification/run-ibex-core.sh; \
	else \
		echo "[INFO] Docker não encontrado; executando no ambiente atual."; \
		IBEX_SOURCE_DIR="$(IBEX_DIR)" "$(CURDIR)/scripts/run-ibex-core.sh"; \
	fi

# Repete a elaboracao tendo nosso wrapper como top-level.
ibex-wrapper:
	@test -d "$(IBEX_DIR)/.git" || { echo "Clone do Ibex ausente: $(IBEX_DIR)"; exit 1; }
	@test -f "$(IBEX_WRAPPER)" || { echo "Wrapper do Ibex ausente: $(IBEX_WRAPPER)"; exit 1; }
	@if command -v docker >/dev/null 2>&1; then \
		docker run --rm --entrypoint bash \
			-e IBEX_TOP_MODULE=chipus_ibex_wrapper \
			-e IBEX_EXTRA_SOURCE=/src/minisoc-rtl/chipus_ibex_wrapper.sv \
			-v "$(IBEX_DIR):/src/ibex:ro" \
			-v "$(MINISOC_ROOT)/sourcecode/rtl:/src/minisoc-rtl:ro" \
			-v "$(CURDIR)/scripts:/qualification:ro" \
			"$(IMAGE)" -lc /qualification/run-ibex-core.sh; \
	else \
		echo "[INFO] Docker não encontrado; executando no ambiente atual."; \
		IBEX_SOURCE_DIR="$(IBEX_DIR)" \
		IBEX_TOP_MODULE=chipus_ibex_wrapper \
		IBEX_EXTRA_SOURCE="$(IBEX_WRAPPER)" \
		"$(CURDIR)/scripts/run-ibex-core.sh"; \
	fi

# Executa firmware no Simple System upstream; requer Docker por instalar pacotes.
ibex-smoke:
	@test -d "$(IBEX_DIR)/.git" || { echo "Clone do Ibex ausente: $(IBEX_DIR)"; exit 1; }
	@if command -v docker >/dev/null 2>&1; then \
		docker run --rm --entrypoint bash -u root -e HOME=/root \
			-v "$(IBEX_DIR):/src/ibex:ro" \
			-v "$(CURDIR)/scripts:/qualification:ro" \
			"$(IMAGE)" -lc /qualification/run-ibex-simple-system.sh; \
	else \
		echo "[ERRO] ibex-smoke instala toolchain e libelf no contêiner efêmero." >&2; \
		echo "       Execute este alvo no terminal WSL, fora do UNIC-CASS." >&2; \
		exit 2; \
	fi

# Mantem o smoke funcional upstream do Croc para comparacao.
croc-smoke:
	@test -d "$(CROC_DIR)/.git" || { echo "Clone do Croc ausente: $(CROC_DIR)"; exit 1; }
	@if command -v docker >/dev/null 2>&1; then \
		docker run --rm --entrypoint bash -u root -e HOME=/root \
			-v "$(CROC_DIR):/src/croc:ro" \
			-v "$(CURDIR)/scripts:/qualification:ro" \
			"$(IMAGE)" -lc /qualification/run-croc-smoke.sh; \
	else \
		echo "[ERRO] croc-smoke instala Bender e a toolchain no contêiner efêmero." >&2; \
		echo "       Execute este alvo no terminal WSL, fora do UNIC-CASS." >&2; \
		exit 2; \
	fi

# Chama o fluxo local firmware + RTL + testbench do CHIPUS.
chipus-soc-smoke:
	"$(MINISOC_ROOT)/scripts/simulation/run-chipus-soc-smoke.sh"
