# Receitas de software. A raiz inclui este arquivo; também aceita make -C sw.
ifndef MINI_SOC_ROOT
.DEFAULT_GOAL := firmware
.PHONY: firmware check-tools
firmware check-tools:
	$(MAKE) -C .. $@
else

FW_BUILD_DIR := $(BUILD_DIR)/firmware
START_SOURCE := sw/common/start.S
C_SOURCE := sw/tests/operations/test.c
LINKER_SCRIPT := sw/common/link.ld
START_OBJECT := $(FW_BUILD_DIR)/start.o
C_OBJECT := $(FW_BUILD_DIR)/test.o
FW_ELF := $(FW_BUILD_DIR)/firmware.elf
FW_MAP := $(FW_BUILD_DIR)/firmware.map
FW_BIN := $(FW_BUILD_DIR)/firmware.bin
FW_HEX := $(FW_BUILD_DIR)/firmware.hex
BOOT_ROM := $(FW_BUILD_DIR)/boot_rom.sv

# Estes parâmetros continuam iguais aos do baseline aprovado.
ARCH_FLAGS := -march=rv32i -mabi=ilp32
ASSEMBLY_FLAGS := $(ARCH_FLAGS) -mno-relax
C_FLAGS := $(ARCH_FLAGS) -O0 -ffreestanding -fno-builtin -fno-pic \
	-fno-pie -fno-stack-protector -msmall-data-limit=0 -mno-relax \
	-Wall -Wextra -Werror
LINK_FLAGS := $(ARCH_FLAGS) -nostdlib -nostartfiles -nodefaultlibs \
	-static -no-pie -Wl,--no-relax -Wl,--build-id=none \
	-Wl,-T,$(LINKER_SCRIPT) -Wl,-Map=$(FW_MAP)

.PHONY: check-tools firmware
# Mesmo com artefatos antigos, validar as ferramentas da sessão atual.
check-tools:
	@command -v $(CC) >/dev/null 2>&1 || { echo "[ERRO] Compilador ausente: $(CC)" >&2; exit 127; }
	@command -v $(OBJCOPY) >/dev/null 2>&1 || { echo "[ERRO] Objcopy ausente: $(OBJCOPY)" >&2; exit 127; }
	@command -v $(PYTHON) >/dev/null 2>&1 || { echo "[ERRO] Python ausente: $(PYTHON)" >&2; exit 127; }
	@echo "[PASS] Ferramentas de firmware disponíveis"

firmware: check-tools $(FW_HEX) $(BOOT_ROM)
	@echo "[PASS] Firmware disponível em $(FW_BUILD_DIR)"

$(FW_BUILD_DIR): | $(BUILD_DIR)
	mkdir -p $@

# Compilação separada: entrada de reset e programa C.
$(START_OBJECT): $(START_SOURCE) sw/Makefile | $(FW_BUILD_DIR)
	$(CC) -c $(ASSEMBLY_FLAGS) -o $@ $<

$(C_OBJECT): $(C_SOURCE) sw/Makefile | $(FW_BUILD_DIR)
	$(CC) -c $(C_FLAGS) -o $@ $<

# Linker reúne objetos e aplica o mapa de memória.
$(FW_ELF): $(START_OBJECT) $(C_OBJECT) $(LINKER_SCRIPT) sw/Makefile
	$(CC) $(LINK_FLAGS) -o $@ $(START_OBJECT) $(C_OBJECT)

$(FW_BIN): $(FW_ELF)
	$(OBJCOPY) -O binary $< $@

# Os conversores upstream continuam referenciados, sem cópias locais.
$(FW_HEX): $(FW_BIN) $(NOX_SCRIPTS)/freedom-bin2hex.py
	$(PYTHON) $(NOX_SCRIPTS)/freedom-bin2hex.py --bit-width 32 $< $@

$(BOOT_ROM): $(FW_HEX) $(NOX_SCRIPTS)/gen_rom.py
	$(PYTHON) $(NOX_SCRIPTS)/gen_rom.py --in_hex $(FW_HEX) --out_v $@

endif
