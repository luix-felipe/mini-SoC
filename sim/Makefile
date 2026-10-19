# Receitas RTL. Também aceita make -C sim test ou make -C sim sim-system.
ifndef MINI_SOC_ROOT
.DEFAULT_GOAL := test
.PHONY: test sim sim-memory sim-system check-sim-tools
test sim sim-memory sim-system check-sim-tools:
	$(MAKE) -C .. $@
else

MEMORY_VVP := $(BUILD_DIR)/tb_simple_memory.vvp
SYSTEM_VVP := $(BUILD_DIR)/tb_picorv32_system.vvp
# rtl/files.f contém somente nomes de fontes locais e comentários.
LOCAL_RTL := $(shell sed '/^[[:space:]]*\#/d; /^[[:space:]]*$$/d' rtl/files.f)

.PHONY: check-sim-tools sim-memory sim-system sim test
check-sim-tools:
	@command -v $(IVERILOG) >/dev/null 2>&1 || { echo "[ERRO] Compilador RTL ausente: $(IVERILOG)" >&2; exit 127; }
	@command -v $(VVP) >/dev/null 2>&1 || { echo "[ERRO] Runtime de simulação ausente: $(VVP)" >&2; exit 127; }
	@echo "[PASS] Ferramentas de simulação disponíveis"

# As listas .f são entradas explícitas do Icarus, relativas à raiz do projeto.
$(MEMORY_VVP): rtl/memory/simple_memory.sv sim/tb/tb_simple_memory.sv \
		sim/filelists/memory.f sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s tb_simple_memory -o $@ -f sim/filelists/memory.f

$(SYSTEM_VVP): $(PICORV32_RTL) $(LOCAL_RTL) sim/tb/tb_picorv32_system.sv \
		rtl/files.f sim/filelists/system.f $(FW_HEX) sim/Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -DFW_WORD_COUNT=$$(wc -l < $(FW_HEX)) \
		-s tb_picorv32_system -o $@ $(PICORV32_RTL) -f sim/filelists/system.f

# O script preserva o código de falha e salva um log por teste.
sim-memory: check-sim-tools $(MEMORY_VVP)
	VVP="$(VVP)" bash sim/run.sh memory $(MEMORY_VVP) $(VVP_ARGS)

sim-system: firmware check-sim-tools $(SYSTEM_VVP)
	VVP="$(VVP)" bash sim/run.sh system $(SYSTEM_VVP) $(VVP_ARGS)

sim: sim-system

test: sim-memory sim-system
	@echo "[PASS] Regressão didática PicoRV32 concluída"

endif
