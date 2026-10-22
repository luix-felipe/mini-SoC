# Receitas RTL. Também aceita make -C sim test ou make -C sim sim-system.
ifndef MINI_SOC_ROOT
.DEFAULT_GOAL := test
.PHONY: test sim sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper check-sim-tools
test sim sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper check-sim-tools:
	$(MAKE) -C .. $@
else

MEMORY_VVP := $(BUILD_DIR)/tb_simple_memory.vvp
WRAPPER_VVP := $(BUILD_DIR)/tb_sram_wrapper.vvp
SYSTEM_VVP := $(BUILD_DIR)/tb_picorv32_system.vvp
SYSTEM_WRAPPER_VVP := $(BUILD_DIR)/tb_picorv32_system_wrapper.vvp
# rtl/files.f contém somente nomes de fontes locais e comentários.
LOCAL_RTL := $(shell sed '/^[[:space:]]*\#/d; /^[[:space:]]*$$/d' rtl/files.f)

.PHONY: check-sim-tools sim-memory sim-wrapper sim-system sim-system-wrapper test-wrapper sim test
check-sim-tools:
	@command -v $(IVERILOG) >/dev/null 2>&1 || { echo "[ERRO] Compilador RTL ausente: $(IVERILOG)" >&2; exit 127; }
	@command -v $(VVP) >/dev/null 2>&1 || { echo "[ERRO] Runtime de simulação ausente: $(VVP)" >&2; exit 127; }
	@echo "[PASS] Ferramentas de simulação disponíveis"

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

# O script preserva o código de falha e salva um log por teste.
sim-memory: check-sim-tools $(MEMORY_VVP)
	VVP="$(VVP)" bash sim/run.sh memory $(MEMORY_VVP) $(VVP_ARGS)

sim-wrapper: check-sim-tools $(WRAPPER_VVP) ## Verifica o wrapper nativo com backend comportamental.
	VVP="$(VVP)" bash sim/run.sh wrapper $(WRAPPER_VVP)

sim-system: firmware check-sim-tools $(SYSTEM_VVP)
	VVP="$(VVP)" bash sim/run.sh system $(SYSTEM_VVP) $(VVP_ARGS)

sim-system-wrapper: firmware check-sim-tools $(SYSTEM_WRAPPER_VVP) ## Mesmo firmware passando pelo wrapper.
	VVP="$(VVP)" bash sim/run.sh system-wrapper $(SYSTEM_WRAPPER_VVP) $(VVP_ARGS)

# Entrega pequena e independente de ADC, pyUVM e do painel experimental.
test-wrapper: sim-memory sim-wrapper sim-system sim-system-wrapper ## Baseline + wrapper isolado e integrado.
	@echo "[PASS] Entrega wrapper nativo: memoria + wrapper + firmware direto e via wrapper"

sim: sim-system

test: sim-memory sim-system
	@echo "[PASS] Regressão didática PicoRV32 concluída"

endif
