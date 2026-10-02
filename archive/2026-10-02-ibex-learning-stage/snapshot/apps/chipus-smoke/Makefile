# Compila o firmware bare-metal usado pelo smoke test do CHIPUS.
# ?= define um valor padrao que ainda pode ser sobrescrito na linha de comando.
BUILD_DIR ?= ../../workspace/apps/chipus-smoke
# Prefixo comum das ferramentas da toolchain cruzada RISC-V.
CROSS_COMPILE ?= riscv64-unknown-elf-
CC := $(CROSS_COMPILE)gcc
OBJCOPY := $(CROSS_COMPILE)objcopy
OBJDUMP := $(CROSS_COMPILE)objdump

# rv32imc: CPU de 32 bits com M (mul/div) e C (instrucoes comprimidas).
# ilp32: int, long e ponteiros de 32 bits. nostdlib/nostartfiles tornam o
# programa independente de sistema operacional e biblioteca C.
CFLAGS := -march=rv32imc -mabi=ilp32 -nostdlib -nostartfiles -ffreestanding \
	-Wall -Wextra -Werror -Wl,--build-id=none -T link.ld

# Alvos phony representam acoes, nao arquivos com esses nomes.
.PHONY: all clean
# O alvo padrao pede a imagem da memoria e o disassembly para inspecao.
all: $(BUILD_DIR)/chipus_smoke.hex $(BUILD_DIR)/chipus_smoke.dis

# A barra vertical e um pre-requisito de ordem: cria o diretorio antes, sem
# recompilar o firmware apenas porque o timestamp do diretorio mudou.
$(BUILD_DIR):
	mkdir -p "$@"

# Compila, monta e liga em um ELF seguindo o mapa definido por link.ld.
$(BUILD_DIR)/chipus_smoke.elf: smoke.S link.ld | $(BUILD_DIR)
	$(CC) $(CFLAGS) -o "$@" smoke.S

# BIN e uma imagem linear opcional, sem simbolos ou metadados ELF.
$(BUILD_DIR)/chipus_smoke.bin: $(BUILD_DIR)/chipus_smoke.elf
	$(OBJCOPY) -O binary "$<" "$@"

# HEX e aceito por readmemh. Subtrair a base 0x10000000 faz a primeira
# palavra do firmware corresponder ao indice zero do array RTL.
$(BUILD_DIR)/chipus_smoke.hex: $(BUILD_DIR)/chipus_smoke.elf
	$(OBJCOPY) --change-addresses=-0x10000000 -O verilog --verilog-data-width=4 "$<" "$@"

# Disassembly traduz as instrucoes de maquina para texto legivel.
$(BUILD_DIR)/chipus_smoke.dis: $(BUILD_DIR)/chipus_smoke.elf
	$(OBJDUMP) -d "$<" > "$@"

clean:
	$(RM) -r "$(BUILD_DIR)"
