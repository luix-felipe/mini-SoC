# Receitas de software. A raiz inclui este arquivo; também aceita make -C sw.
ifndef MINI_SOC_ROOT
.DEFAULT_GOAL := firmware
.PHONY: firmware firmware-adc-irq firmware-adc-filter check-tools
firmware firmware-adc-irq firmware-adc-filter check-tools:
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
ADC_IRQ_DIR := $(BUILD_DIR)/adc-irq
ADC_FILTER_DIR := $(BUILD_DIR)/adc-filter
ADC_IRQ_ELF := $(ADC_IRQ_DIR)/test.elf
ADC_IRQ_HEX := $(ADC_IRQ_DIR)/test.hex
ADC_FILTER_ELF := $(ADC_FILTER_DIR)/firmware.elf
ADC_FILTER_HEX := $(ADC_FILTER_DIR)/firmware.hex
PICORV32_FW_DIR := $(IP_CANDIDATES_DIR)/riscv/picorv32/firmware

# rv32i seleciona as instruções inteiras de 32 bits. ilp32 define int,
# long e ponteiros com 32 bits. O startup do projeto substitui o padrão
# do compilador e o linker usa o mapa de sw/common/link.ld.
ARCH_FLAGS := -march=rv32i -mabi=ilp32
ASSEMBLY_FLAGS := $(ARCH_FLAGS) -mno-relax
C_FLAGS := $(ARCH_FLAGS) -O0 -ffreestanding -fno-builtin -fno-pic \
	-fno-pie -fno-stack-protector -msmall-data-limit=0 -mno-relax \
	-Wall -Wextra -Werror
LINK_FLAGS := $(ARCH_FLAGS) -nostdlib -nostartfiles -nodefaultlibs \
	-static -no-pie -Wl,--no-relax -Wl,--build-id=none \
	-Wl,-T,$(LINKER_SCRIPT)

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
	$(CC) $(LINK_FLAGS) -Wl,-Map=$(FW_MAP) -o $@ $(START_OBJECT) $(C_OBJECT)

# O ELF conserva símbolos para inspeção. objcopy extrai os bytes que
# serão carregados na RAM. O conversor NoX agrupa quatro bytes por linha.
$(FW_BIN): $(FW_ELF)
	$(OBJCOPY) -O binary $< $@

# Os conversores upstream continuam referenciados, sem cópias locais.
$(FW_HEX): $(FW_BIN) $(NOX_SCRIPTS)/freedom-bin2hex.py
	$(PYTHON) $(NOX_SCRIPTS)/freedom-bin2hex.py --bit-width 32 $< $@

# ROM de referência do teste de operações. Os TBs carregam o HEX na RAM.
$(BOOT_ROM): $(FW_HEX) $(NOX_SCRIPTS)/gen_rom.py
	$(PYTHON) $(NOX_SCRIPTS)/gen_rom.py --in_hex $(FW_HEX) --out_v $@

# Firmware dos testes integrados. Mantém as imagens e mapas separados.
.PHONY: firmware-adc-irq firmware-adc-filter
firmware-adc-irq: check-tools $(ADC_IRQ_HEX)
	@echo "[PASS] Firmware de interrupção em $(ADC_IRQ_DIR)"

firmware-adc-filter: check-tools $(ADC_FILTER_HEX)
	@echo "[PASS] Firmware de média móvel em $(ADC_FILTER_DIR)"

$(ADC_IRQ_DIR) $(ADC_FILTER_DIR): | $(BUILD_DIR)
	mkdir -p $@

$(ADC_IRQ_ELF): sw/tests/adc_irq/test.S $(PICORV32_FW_DIR)/custom_ops.S $(LINKER_SCRIPT) sw/Makefile | $(ADC_IRQ_DIR)
	$(CC) $(LINK_FLAGS) -mno-relax -I$(PICORV32_FW_DIR) -Wl,-Map=$(ADC_IRQ_DIR)/test.map -o $@ $<

$(ADC_FILTER_DIR)/start.o: sw/tests/adc_filter/start.S $(PICORV32_FW_DIR)/custom_ops.S sw/Makefile | $(ADC_FILTER_DIR)
	$(CC) -c $(ASSEMBLY_FLAGS) -I$(PICORV32_FW_DIR) -o $@ $<

# O filtro troca -O0 por -Os para priorizar o tamanho do código em 4 KiB.
# Na receita, $< é o fonte C e $@ é o objeto gerado para a aplicação.
$(ADC_FILTER_DIR)/test.o: sw/tests/adc_filter/test.c sw/Makefile | $(ADC_FILTER_DIR)
	$(CC) -c $(filter-out -O0,$(C_FLAGS)) -Os -o $@ $<

$(ADC_FILTER_ELF): $(ADC_FILTER_DIR)/start.o $(ADC_FILTER_DIR)/test.o $(LINKER_SCRIPT) sw/Makefile
	$(CC) $(LINK_FLAGS) -Wl,-Map=$(ADC_FILTER_DIR)/firmware.map -o $@ $(ADC_FILTER_DIR)/start.o $(ADC_FILTER_DIR)/test.o

$(ADC_IRQ_DIR)/test.bin: $(ADC_IRQ_ELF)
	$(OBJCOPY) -O binary $< $@

$(ADC_FILTER_DIR)/firmware.bin: $(ADC_FILTER_ELF)
	$(OBJCOPY) -O binary $< $@

$(ADC_IRQ_HEX): $(ADC_IRQ_DIR)/test.bin $(NOX_SCRIPTS)/freedom-bin2hex.py
	$(PYTHON) $(NOX_SCRIPTS)/freedom-bin2hex.py --bit-width 32 $< $@

$(ADC_FILTER_HEX): $(ADC_FILTER_DIR)/firmware.bin $(NOX_SCRIPTS)/freedom-bin2hex.py
	$(PYTHON) $(NOX_SCRIPTS)/freedom-bin2hex.py --bit-width 32 $< $@

endif
