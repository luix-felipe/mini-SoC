# Receitas RTL. Também aceita make -C sim test ou make -C sim sim-system.
ifndef MINI_SOC_ROOT
.DEFAULT_GOAL := test
.PHONY: test sim sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper sim-adc-model test-adc-model test-adc-regbank check-sim-tools
test sim sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper sim-adc-model test-adc-model test-adc-regbank check-sim-tools:
	$(MAKE) -C .. $@
else

MEMORY_VVP := $(BUILD_DIR)/tb_simple_memory.vvp
WRAPPER_VVP := $(BUILD_DIR)/tb_sram_wrapper.vvp
SYSTEM_VVP := $(BUILD_DIR)/tb_picorv32_system.vvp
SYSTEM_WRAPPER_VVP := $(BUILD_DIR)/tb_picorv32_system_wrapper.vvp
ADC_MODEL_VVP := $(BUILD_DIR)/tb_sar_adc_model.vvp
VERILATOR ?= verilator
ADC_REGBANK_TB_DIR := $(ADC_REGBANK_DIR)/obj_dir
SIM_TOOLCHAIN := $(BUILD_DIR)/.icarus-toolchain
# rtl/files.f contém somente nomes de fontes locais e comentários.
LOCAL_RTL := $(shell sed '/^[[:space:]]*\#/d; /^[[:space:]]*$$/d' rtl/files.f)

.PHONY: check-sim-tools sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper sim-adc-model test-adc-model sim test
check-sim-tools:
	@command -v $(IVERILOG) >/dev/null 2>&1 || { echo "[ERRO] Compilador RTL ausente: $(IVERILOG)" >&2; exit 127; }
	@command -v $(VVP) >/dev/null 2>&1 || { echo "[ERRO] Runtime de simulação ausente: $(VVP)" >&2; exit 127; }
	@echo "[PASS] Ferramentas de simulação disponíveis"

# O .vvp guarda caminhos de bibliotecas da instalação que o compilou.
# Atualiza a marca só quando a dupla iverilog/vvp muda no build compartilhado.
.PHONY: force-sim-toolchain
$(SIM_TOOLCHAIN): force-sim-toolchain | check-sim-tools $(BUILD_DIR)
	@set -e -o pipefail; \
	stamp=$$(mktemp "$@.XXXXXX"); \
	trap 'rm -f "$$stamp"' EXIT; \
	{ command -v $(IVERILOG); $(IVERILOG) -V 2>&1 | sed -n '1p'; \
	  command -v $(VVP); $(VVP) -V 2>&1 | sed -n '1p'; } > "$$stamp"; \
	if ! cmp -s "$$stamp" "$@"; then mv "$$stamp" "$@"; fi

$(MEMORY_VVP) $(WRAPPER_VVP) $(SYSTEM_VVP) $(SYSTEM_WRAPPER_VVP) $(ADC_MODEL_VVP): $(SIM_TOOLCHAIN)

# As listas .f são entradas explícitas do Icarus, relativas à raiz do projeto.
$(MEMORY_VVP): rtl/memory/simple_memory.sv sim/tb/tb_simple_memory.sv \
		sim/filelists/memory.f sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_simple_memory -o $@ -f sim/filelists/memory.f

$(WRAPPER_VVP): rtl/memory/simple_memory.sv rtl/memory/sram_wrapper.sv \
		sim/tb/tb_sram_wrapper.sv sim/filelists/wrapper.f sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_sram_wrapper -o $@ -f sim/filelists/wrapper.f

$(SYSTEM_VVP): $(PICORV32_RTL) $(LOCAL_RTL) sim/tb/tb_picorv32_system.sv \
		rtl/files.f sim/filelists/system.f $(FW_HEX) sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -DFW_WORD_COUNT=$$(wc -l < $(FW_HEX)) \
		-s tb_picorv32_system -o $@ $(PICORV32_RTL) -f sim/filelists/system.f

$(SYSTEM_WRAPPER_VVP): $(PICORV32_RTL) $(LOCAL_RTL) sim/tb/tb_picorv32_system.sv \
		rtl/files.f sim/filelists/system.f $(FW_HEX) sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -DUSE_SRAM_WRAPPER -DFW_WORD_COUNT=$$(wc -l < $(FW_HEX)) \
		-s tb_picorv32_system -o $@ $(PICORV32_RTL) -f sim/filelists/system.f

$(ADC_MODEL_VVP): sim/models/sar_adc_model.sv rtl/analog/sar_adc_wrapper.sv \
		rtl/peripherals/adc_ctrl/adc_result_capture.sv sim/tb/tb_sar_adc_model.sv \
		sim/filelists/adc.f sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_sar_adc_model -o $@ -f sim/filelists/adc.f

# O script preserva o código de falha e salva um log por teste.
sim-memory: check-sim-tools $(MEMORY_VVP)
	VVP="$(VVP)" bash sim/run.sh memory $(MEMORY_VVP) $(VVP_ARGS)

sim-wrapper: check-sim-tools $(WRAPPER_VVP) ## Verifica o wrapper nativo com backend comportamental.
	VVP="$(VVP)" bash sim/run.sh wrapper $(WRAPPER_VVP)

sim-system: firmware check-sim-tools $(SYSTEM_VVP)
	VVP="$(VVP)" bash sim/run.sh system $(SYSTEM_VVP) $(VVP_ARGS)

sim-system-wrapper: firmware check-sim-tools $(SYSTEM_WRAPPER_VVP) ## Mesmo firmware passando pelo wrapper.
	VVP="$(VVP)" bash sim/run.sh system-wrapper $(SYSTEM_WRAPPER_VVP) $(VVP_ARGS)

sim-adc-model: check-sim-tools $(ADC_MODEL_VVP) ## Modelo ADC, wrapper e capturador, com codigos variaveis.
	VVP="$(VVP)" bash sim/run.sh adc-model $(ADC_MODEL_VVP) $(VVP_ARGS)

# Cada caso negativo precisa falhar pelo motivo esperado. Timeout ou erro de
# ferramenta nao comprovam que o checker detectou o problema injetado.
test-adc-model: sim-adc-model ## Caso normal e quatro falhas intencionais do modelo.
	@set -e; \
	declare -A expected_failures=( \
		[bad_expected]="[FAIL] SAR_ADC_MODEL: codigo=" \
		[request_busy]="[FAIL] SAR_ADC_MODEL: pedido fora do estado livre" \
		[calibration]="[FAIL] SAR_ADC_MODEL: calibracao fora do contrato do modelo" \
		[unknown_code]="[FAIL] SAR_ADC_MODEL: amostra X/Z" ); \
	for test_case in bad_expected request_busy calibration unknown_code; do \
		log_file="$(BUILD_DIR)/logs/adc-model-$$test_case.log"; \
		if $(VVP) -N $(ADC_MODEL_VVP) +$$test_case > "$$log_file" 2>&1; then \
			echo "[FAIL] Teste negativo aceito: $$test_case"; exit 1; \
		fi; \
		if ! grep -Fq "$${expected_failures[$$test_case]}" "$$log_file"; then \
			cat "$$log_file"; exit 1; \
		fi; \
		echo "[PASS] falha intencional detectada: $$test_case"; \
	done

# O Icarus não elabora as structs não empacotadas do RTL gerado pelo PeakRDL.
.PHONY: test-adc-regbank
test-adc-regbank: gen-adc-regbank
	@command -v "$(VERILATOR)" >/dev/null 2>&1 || { echo "[ERRO] Simulador ausente: $(VERILATOR)" >&2; exit 127; }
	"$(VERILATOR)" --binary --timing --timescale 1ns/1ps --top-module tb_adc_regbank \
		--Mdir $(ADC_REGBANK_TB_DIR) sim/verilator/adc-regbank.vlt \
		$(ADC_REGBANK_PKG) $(ADC_REGBANK_RTL) sim/tb/tb_adc_regbank.sv
	@mkdir -p $(BUILD_DIR)/logs
	@set -o pipefail; $(ADC_REGBANK_TB_DIR)/Vtb_adc_regbank 2>&1 | tee $(BUILD_DIR)/logs/adc-regbank.log

# Entrega pequena e independente de ADC, pyUVM e do painel experimental.
test-wrapper: sim-memory sim-wrapper sim-system sim-system-wrapper ## Baseline + wrapper isolado e integrado.
	@echo "[PASS] Entrega wrapper nativo: memoria + wrapper + firmware direto e via wrapper"

sim: sim-system

test: sim-memory sim-system
	@echo "[PASS] Regressão didática PicoRV32 concluída"

endif
