# Fachada curta para os testes: este Makefile delega o trabalho real para
# scripts ou para o Makefile de qualification. Ele nao contem ferramentas EDA.
# lastword MAKEFILE_LIST encontra este arquivo mesmo com make -C.
PIPE_CLEAN_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
MINISOC_ROOT := $(abspath $(PIPE_CLEAN_DIR)/..)
WORKSPACE_ROOT := $(abspath $(MINISOC_ROOT)/..)
QUALIFICATION_DIR := $(MINISOC_ROOT)/experiments/riscv-core-qualification
IBEX_DIR := $(WORKSPACE_ROOT)/ip-candidates/riscv/ibex
CROC_DIR := $(WORKSPACE_ROOT)/ip-candidates/riscv/croc

.PHONY: show ibex-core ibex-wrapper ibex-smoke croc-smoke chipus-soc-smoke librelane-prepare librelane-croc-prepare

# Exibe caminhos e commits usados como evidencia de reproducibilidade.
show:
	@echo "Workspace .......... $(WORKSPACE_ROOT)"
	@echo "Repositorio mini-SoC $(MINISOC_ROOT)"
	@echo "Ibex oficial ....... $(IBEX_DIR)"
	@echo "Croc oficial ....... $(CROC_DIR)"
	@echo "Scripts de teste ... $(QUALIFICATION_DIR)"
	@echo
	@echo "Ibex commit: $$(git -C "$(IBEX_DIR)" rev-parse HEAD)"
	@echo "Croc commit: $$(git -C "$(CROC_DIR)" rev-parse HEAD)"

# $(MAKE) preserva flags e variaveis ao chamar outro Makefile.
ibex-core:
	$(MAKE) -C "$(QUALIFICATION_DIR)" ibex-core

ibex-wrapper:
	$(MAKE) -C "$(QUALIFICATION_DIR)" ibex-wrapper

ibex-smoke:
	$(MAKE) -C "$(QUALIFICATION_DIR)" ibex-smoke

croc-smoke:
	$(MAKE) -C "$(QUALIFICATION_DIR)" croc-smoke

chipus-soc-smoke:
	$(MAKE) -C "$(QUALIFICATION_DIR)" chipus-soc-smoke

# Gera a arvore ordenada de RTL do Ibex para consumo do LibreLane.
librelane-prepare:
	"$(MINISOC_ROOT)/scripts/sources/prepare-ibex-sources.sh"

# Gera a arvore equivalente usando a filelist produzida pelo Bender.
librelane-croc-prepare:
	"$(MINISOC_ROOT)/scripts/sources/prepare-croc-sources.sh"
