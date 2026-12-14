# Entrada única do projeto. Executar os alvos a partir de mini-SoC.
# As receitas detalhadas ficam separadas por responsabilidade.
.DEFAULT_GOAL := help
SHELL := /bin/bash
MINI_SOC_ROOT := $(CURDIR)

RISCV_PREFIX ?= riscv64-unknown-elf-
CC := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
PYTHON ?= python3
IVERILOG ?= iverilog
VVP ?= vvp
VVP_ARGS ?=

# IPs continuam nos clones oficiais, ao lado de mini-SoC.
# A opção permite testar também um worktree sem copiar os IPs.
IP_CANDIDATES_DIR ?= ../ip-candidates
PICORV32_RTL := $(IP_CANDIDATES_DIR)/riscv/picorv32/picorv32.v
NOX_SCRIPTS ?= $(IP_CANDIDATES_DIR)/socs/nox/sw/bootloader/scripts
BUILD_DIR := build

.PHONY: help clean
help:
	@echo "make firmware    C/assembly -> ELF -> BIN -> HEX -> ROM de referência"
	@echo "make sim-memory  teste unitário da memória"
	@echo "make sim-system  CPU + memória + firmware (make sim é um atalho)"
	@echo "make sim-wrapper teste isolado do wrapper nativo comportamental"
	@echo "make sim-system-wrapper  mesmo firmware executado pelo wrapper"
	@echo "make test-wrapper  baseline + wrapper isolado e integrado; ver docs/memory-wrapper.md"
	@echo "make sim-adc-model  modelo ADC + wrapper + capturador; VVP_ARGS=+vcd gera waveform"
	@echo "make test-adc-model  teste do modelo ADC e quatro falhas intencionais"
	@echo "make gen-adc-regbank  gera o banco de registradores a partir do SystemRDL"
	@echo "make test-adc-regbank  verifica o banco de registradores isolado no Verilator"
	@echo "make test        regressão funcional dos dois testes"
	@echo "make clean       remove somente build/"
	@echo ""
	@echo "Inspecionar: make -nB test"
	@echo "Waveform:   make sim-system VVP_ARGS=+vcd"
	@echo "Logs de simulação: build/logs/"
	@echo "Síntese e P&R: ler flow/README.md; fluxo com macros ainda pendente"

# Os includes organizam receitas; não criam camadas de execução ocultas.
include sw/Makefile
include flow/adc-regbank.mk
include sim/Makefile

$(BUILD_DIR):
	mkdir -p $@

# O alvo é deliberadamente fixo para não apagar um caminho externo por engano.
clean:
	rm -rf -- build
