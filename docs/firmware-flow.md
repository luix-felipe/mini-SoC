# Aula — do programa C à memória do PicoRV32

> Caminhos atualizados em 2026-10-19 para a estrutura sw/rtl/sim/flow.
> Datas e números de linha dos logs históricos descrevem as execuções originais.

## 1. Objetivo desta aula

Esta aula explica a preparação de um firmware bare-metal para o sistema didático
PicoRV32. O objetivo não é decorar comandos, mas entender qual transformação cada
ferramenta realiza e por que cada arquivo existe.

Ao final da preparação, o caminho é:

```text
sw/common/start.S ─┐
                  ├─ compilação ─→ start.o + test.o
sw/tests/operations/test.c  ─┘                       │
                                          │ linkedição usando link.ld
                                          ▼
                                    firmware.elf
                                          │ objcopy
                                          ▼
                                    firmware.bin
                                          │ freedom-bin2hex.py
                                          ▼
                                    firmware.hex
                                          │ gen_rom.py
                                          ▼
                                     boot_rom.sv
```

O processador não executa C, assembly textual, ELF ou Verilog. Ele executa
instruções binárias presentes na memória. As ferramentas acima produzem essas
instruções e as posicionam nos endereços esperados pelo hardware.

## 2. Arquivos envolvidos

| Arquivo | Responsabilidade |
| --- | --- |
| `sw/common/start.S` | ponto inicial após o reset, pilha, chamada de `main` e envio do resultado |
| `sw/tests/operations/test.c` | teste das operações executadas pelo processador |
| `sw/common/link.ld` | organização do código, dados e pilha na memória de 4 KiB |
| `rtl/memory/simple_memory.sv` | memória unificada de instruções e dados |
| `rtl/picorv32_system.sv` | CPU, decodificação da RAM e registrador `tohost` |
| `sim/tb/tb_picorv32_system.sv` | clock, reset, timeout e verificação do resultado |

Os arquivos de `build/` são produtos regeneráveis e não devem ser versionados.

## 3. Estado inicial do processador

Depois da liberação do reset, o PicoRV32 começa pelo endereço configurado em
`PROGADDR_RESET`:

```systemverilog
.PROGADDR_RESET(32'h0000_0000)
```

Portanto, a primeira instrução do firmware precisa estar em `0x00000000`. Não há
Linux nem outro sistema operacional para preparar o programa e chamar `main()`.
Essa preparação é responsabilidade de `_start`, em `sw/common/start.S`.

O mapa mínimo deste laboratório é:

```text
0x00000000  +-----------------------------------+
            | _start, main, constantes e dados |
            |                                   |
0x00000f00  +-----------------------------------+
            | pilha reservada: 256 bytes        |
0x00001000  +-----------------------------------+ fim da RAM

0x10000000  registrador tohost implementado no RTL
```

O `tohost` não pertence à RAM. Ele é um registrador mapeado em memória que o
testbench observa para saber quando o firmware terminou.

## 4. O código de inicialização `start.S`

O fluxo executado por `_start` é:

```text
configurar sp
    ↓
chamar main
    ↓
receber o retorno em a0
    ↓
escrever a0 no tohost
    ↓
entrar em um loop de segurança
```

Trecho essencial:

```asm
_start:
    la sp, __stack_top
    call main
    li t0, 0x10000000
    sw a0, 0(t0)
1:
    j 1b
```

Registradores utilizados:

| Nome ABI | Registrador | Uso nesta rotina |
| --- | --- | --- |
| `sp` | `x2` | aponta para o topo atual da pilha |
| `ra` | `x1` | endereço de retorno da chamada de função |
| `a0` | `x10` | recebe o valor retornado por `main()` |
| `t0` | `x5` | guarda temporariamente o endereço do `tohost` |

`la`, `call`, `li` e `j` são pseudoinstruções: o assembler pode expandi-las em
uma ou mais instruções reais. Por exemplo, a carga da pilha foi codificada como:

```text
00001117  auipc sp, 0x1
00010113  addi  sp, sp, 0
```

Como a primeira instrução está no endereço zero, o resultado é `sp = 0x1000`.

A diretiva `.option norvc` impede o assembler de usar instruções comprimidas. Isso
corresponde à configuração atual `.COMPRESSED_ISA(0)` do core.

## 5. O teste bare-metal em C

`sw/tests/operations/test.c` não usa `printf`, arquivos, sistema operacional ou biblioteca C
em tempo de execução. Ele testa soma, subtração, operações lógicas e deslocamentos.

O retorno identifica o resultado:

| Retorno | Significado |
| --- | --- |
| `1` | todas as operações passaram |
| `2` | falha na soma |
| `3` | falha na subtração |
| `4` | falha no AND |
| `5` | falha no OR |
| `6` | falha no XOR |
| `7` | falha no deslocamento à esquerda |
| `8` | falha no deslocamento à direita |

As variáveis de entrada foram declaradas `volatile` para provocar acessos reais à
memória e impedir que o compilador transforme todo o teste em uma única constante.
Com isso, o teste também exercita a pilha e a interface CPU–RAM.

Pela ABI RISC-V, o retorno de `main()` fica em `a0`. O startup escreve esse valor em
`0x10000000`, completando o protocolo com o testbench.

## 6. O linker script `link.ld`

Compilar cada fonte não basta. É necessário definir onde cada parte ficará na RAM.
Esse trabalho é realizado pelo linker com as regras de `sw/common/link.ld`.

```ld
MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 4K
}
```

As principais seções são:

| Seção | Conteúdo |
| --- | --- |
| `.text` | instruções executáveis, começando por `_start` |
| `.rodata` | constantes somente para leitura |
| `.data` | variáveis globais inicializadas |
| `.bss` | variáveis globais inicialmente zeradas |

O script também cria símbolos:

```text
__firmware_end  fim do conteúdo ocupado pelo firmware
__stack_bottom  0x00000f00
__stack_top     0x00001000
```

O `ASSERT` impede a geração de um firmware cujo código e dados invadam os 256 bytes
reservados para a pilha. Reservar a região não mede o uso dinâmico da pilha; apenas
cria uma separação mínima apropriada para este teste pequeno.

## 7. A cross-toolchain

O host é x86-64, mas o programa precisa conter instruções RISC-V. Por isso é usada
uma cross-toolchain GNU bare-metal:

```text
riscv64-unknown-elf-gcc
riscv64-unknown-elf-objdump
riscv64-unknown-elf-objcopy
riscv64-unknown-elf-nm
```

Apesar do prefixo `riscv64`, as opções abaixo solicitam código de 32 bits:

```text
-march=rv32i   ISA base RV32I
-mabi=ilp32    int, long e ponteiros com 32 bits
```

Versão observada no host desta execução:

```text
riscv64-unknown-elf-gcc (13.2.0-11ubuntu1+12) 13.2.0
target: riscv64-unknown-elf
```

## 8. Compilação separada

### 8.1 Assembly para objeto

```bash
mkdir -p build/firmware

riscv64-unknown-elf-gcc \
  -c \
  -march=rv32i \
  -mabi=ilp32 \
  -mno-relax \
  -o build/firmware/start.o \
  sw/common/start.S
```

`-c` manda compilar sem ligar o programa completo. O resultado é um objeto
relocável. A extensão maiúscula `.S` permite pré-processamento antes do assembler.

Inspeção executada:

```bash
riscv64-unknown-elf-objdump -f build/firmware/start.o
riscv64-unknown-elf-nm build/firmware/start.o
```

Resultado relevante:

```text
file format elf32-littleriscv
U main
U __stack_top
00000000 T _start
```

`T` significa símbolo definido em código. `U` significa que o símbolo ainda será
resolvido durante a linkedição; nessa fase não era um erro.

### 8.2 C para objeto

```bash
riscv64-unknown-elf-gcc \
  -c \
  -march=rv32i \
  -mabi=ilp32 \
  -O0 \
  -ffreestanding \
  -fno-builtin \
  -fno-pic \
  -fno-pie \
  -fno-stack-protector \
  -msmall-data-limit=0 \
  -mno-relax \
  -Wall \
  -Wextra \
  -Werror \
  -o build/firmware/test.o \
  sw/tests/operations/test.c
```

Grupos de opções:

| Grupo | Opções | Finalidade |
| --- | --- | --- |
| arquitetura | `-march`, `-mabi` | selecionar RV32I e ABI de 32 bits |
| observação didática | `-O0` | evitar otimizações agressivas |
| bare-metal | `-ffreestanding`, `-fno-builtin` | não pressupor ambiente C hospedado |
| código fixo | `-fno-pic`, `-fno-pie` | usar os endereços do linker script |
| independência | `-fno-stack-protector`, `-msmall-data-limit=0` | evitar suporte implícito ainda não inicializado |
| diagnóstico | `-Wall`, `-Wextra`, `-Werror` | transformar avisos relevantes em erros |

O objeto resultante definiu somente:

```text
00000000 T main
```

## 9. Linkedição e ELF

Os dois objetos foram combinados com o mapa de memória:

```bash
riscv64-unknown-elf-gcc \
  -march=rv32i \
  -mabi=ilp32 \
  -nostdlib \
  -nostartfiles \
  -nodefaultlibs \
  -static \
  -no-pie \
  -Wl,--no-relax \
  -Wl,--build-id=none \
  -Wl,-T,sw/common/link.ld \
  -Wl,-Map=build/firmware/firmware.map \
  -o build/firmware/firmware.elf \
  build/firmware/start.o \
  build/firmware/test.o
```

`-nostdlib`, `-nostartfiles` e `-nodefaultlibs` impedem a inclusão automática de um
runtime ou de bibliotecas que este sistema ainda não oferece. As opções `-Wl,...`
são encaminhadas pelo GCC ao linker.

O linker resolveu as referências cruzadas:

```text
start.o precisa de main         → encontrado em test.o
start.o precisa de stack_top    → criado por link.ld
```

Resultado observado:

```text
00000000 T _start
0000001c T main
00000140 B __firmware_end
00000f00 A __stack_bottom
00001000 B __stack_top
```

O arquivo `firmware.elf` guarda código, endereços, seções e símbolos de depuração.
Seu tamanho no sistema de arquivos não é igual à quantidade de memória ocupada no
chip. `riscv64-unknown-elf-size` mostrou 320 bytes carregáveis.

## 10. Ferramentas de inspeção

Estes comandos não modificam o firmware:

```bash
riscv64-unknown-elf-objdump -f build/firmware/firmware.elf
riscv64-unknown-elf-size build/firmware/firmware.elf
riscv64-unknown-elf-nm -n build/firmware/firmware.elf
```

| Ferramenta | Pergunta respondida |
| --- | --- |
| `objdump -f` | qual arquitetura, formato e endereço inicial? |
| `size` | quantos bytes de código, dados e BSS? |
| `nm` | quais símbolos existem e em quais endereços? |
| arquivo `.map` | por que cada seção e símbolo foi colocado naquele endereço? |

## 11. De ELF para BIN

```bash
riscv64-unknown-elf-objcopy \
  -O binary \
  build/firmware/firmware.elf \
  build/firmware/firmware.bin
```

O `objcopy` removeu tabelas de símbolos e outros metadados do ELF, preservando os
bytes carregáveis. O resultado observado foi:

```text
firmware.elf  aproximadamente 5,3 KiB com metadados
firmware.bin  exatamente 320 bytes carregáveis
```

## 12. De BIN para HEX

Foi usado o script de referência do NoX:

```bash
python3 \
  ../ip-candidates/socs/nox/sw/bootloader/scripts/freedom-bin2hex.py \
  --bit-width 32 \
  build/firmware/firmware.bin \
  build/firmware/firmware.hex
```

O script agrupa quatro bytes por linha e inverte a apresentação dos bytes para
representar corretamente cada palavra little-endian em Verilog.

```text
320 bytes / 4 bytes por palavra = 80 linhas
```

Cada linha corresponde diretamente à memória:

```text
linha 0 → memory[0] → 0x00000000
linha 1 → memory[1] → 0x00000004
linha 2 → memory[2] → 0x00000008
```

As primeiras palavras observadas foram:

```text
00001117
00010113
00000097
014080e7
100002b7
00a2a023
0000006f
```

Elas configuram a pilha, chamam `main`, escrevem o retorno no `tohost` e entram no
loop de segurança.

## 13. De HEX para ROM comportamental

O `gen_rom.py` de referência do NoX foi executado assim:

```bash
python3 \
  ../ip-candidates/socs/nox/sw/bootloader/scripts/gen_rom.py \
  --in_hex build/firmware/firmware.hex \
  --out_v build/firmware/boot_rom.sv
```

Ele converteu cada linha em uma alternativa de `case`:

```systemverilog
'd0: data <= 32'h00001117;
'd1: data <= 32'h00010113;
```

O atributo `(*rom_style = "block"*)` é uma sugestão de inferência voltada
principalmente a ferramentas FPGA. Ele não muda a simulação e pode ser ignorado por
ferramentas que não o reconheçam.

Essa ROM ainda não substitui `simple_memory`: o programa precisa escrever na pilha,
enquanto `boot_rom` aceita somente leituras. Neste laboratório serão mantidas duas
formas para fins de estudo:

1. `firmware.hex` carregado na RAM unificada por `$readmemh`;
2. `boot_rom.sv` como exemplo de ROM comportamental gerada.

Uma arquitetura com ROM de boot e RAM separada exigiria decodificação e interfaces
adicionais.

## 14. Como isso aparece na indústria

O encadeamento conceitual é industrial:

```text
fontes → objetos → ELF → imagem de memória → execução
```

No trabalho diário, Make, CMake, Ninja, um SDK ou uma integração contínua costuma
esconder os comandos atrás de alvos como:

```bash
make firmware
make sim
```

A automação não elimina as etapas; apenas as reproduz na ordem correta. Executá-las
manualmente uma vez ajuda a diagnosticar erros de startup, ISA, ABI, linkedição,
endereços e preload.

Em sistemas maiores, o firmware pode entrar na memória por `$readmemh`, backdoor do
simulador, JTAG, ROM de boot ou carregamento a partir de SPI Flash. Em ASIC, a SRAM
normalmente será uma macro física, e sua inicialização de power-up não deve ser
confundida com o preload comportamental usado no testbench.

## 15. Carga e execução do firmware compilado

Primeiro foi comprovada a preparação da imagem:

```text
C/assembly → objetos RV32I → ELF → BIN → HEX → ROM comportamental
```

As quatro instruções codificadas manualmente no testbench foram então substituídas
pela carga da imagem compilada:

```systemverilog
initial begin
    $display(
        "[INFO] Carregando firmware: build/firmware/firmware.hex"
    );

    $readmemh(
        "build/firmware/firmware.hex",
        dut.u_memory.memory,
        0,
        79
    );
end
```

O RTL foi recompilado a partir da raiz de `mini-SoC`:

```bash
iverilog \
  -g2012 \
  -DFW_WORD_COUNT=$(wc -l < build/firmware/firmware.hex) \
  -s tb_picorv32_system \
  -o build/tb_picorv32_system.vvp \
  ../ip-candidates/riscv/picorv32/picorv32.v \
  rtl/memory/simple_memory.sv \
  rtl/picorv32_system.sv \
  sim/tb/tb_picorv32_system.sv

vvp -N build/tb_picorv32_system.vvp
```

Resultado observado em 2026-10-12:

```text
[INFO] Carregando firmware: build/firmware/firmware.hex
[PASS] PICORV32_SYSTEM: tohost=0x00000001 ciclos=386
sim/tb/tb_picorv32_system.sv:87: $finish called at 3955000 (1ps)
```

O `PASS` prova em conjunto:

1. o reset iniciou a execução em `_start`, no endereço zero;
2. `_start` configurou a pilha e chamou `main`;
3. o PicoRV32 executou o teste C compilado para RV32I;
4. buscas de instruções e acessos de pilha passaram pela memória unificada;
5. `main` retornou `1` em `a0`;
6. o startup escreveu o resultado em `0x10000000`;
7. o RTL reconheceu o `tohost` e o testbench encerrou deterministicamente.

Classificação desta etapa: **SMOKE-PASS didático**.

Este teste não comprova toda a ISA RV32I, todas as condições de barramento ou uma
SRAM física. Ele comprova o caminho específico exercitado pelo firmware atual.

## 16. Automação didática com Make

Depois da validação manual, os mesmos comandos foram organizados no `Makefile` da
raiz. A automação preserva níveis de teste diferentes:

| Alvo | O que verifica |
| --- | --- |
| `make firmware` | C/assembly → objetos → ELF → BIN → HEX → ROM de referência |
| `make sim-memory` | memória isolada, handshake, palavra completa e byte strobes |
| `make sim-system` | CPU + memória + firmware + `tohost` |
| `make sim` | atalho compatível para `sim-system` |
| `make test` | regressão funcional completa: memória e sistema |
| `make clean` | remove somente produtos regeneráveis de `build/` |

Antes da execução, a expansão pode ser inspecionada sem alterar arquivos:

```bash
make -n test
```

`-n` mostra as receitas sem executá-las. Para uma auditoria completa, `-B` força a
reconstrução mesmo quando as datas indicam que os produtos estão atualizados:

```bash
make -B test
```

No uso normal basta `make test`; o Make recompila apenas o que foi afetado por uma
alteração. Os alvos `check-tools` e `check-sim-tools` separam as dependências de
software das ferramentas usadas para compilar e executar o RTL.

O número de palavras do firmware não está codificado no testbench. A receita conta
as linhas do HEX e passa o total ao Icarus:

```text
-DFW_WORD_COUNT=$(wc -l < build/firmware/firmware.hex)
```

O `$readmemh` carrega exatamente esse intervalo. Portanto, alterar o programa C não
exige atualizar manualmente um limite e não produz aviso de RAM parcialmente
preenchida.

Resultado limpo observado em 2026-10-13:

```text
[PASS] Ferramentas de firmware disponíveis
[PASS] Firmware disponível em build/firmware
[PASS] Ferramentas de simulação disponíveis
[INFO] Carregando firmware: build/firmware/firmware.hex (80 palavras)
[PASS] PICORV32_SYSTEM: tohost=0x00000001 ciclos=386
[PASS] Regressão didática PicoRV32 concluída
exit=0
```

Uma waveform é opcional e deve ser gerada somente quando houver uma pergunta a
responder:

```bash
make sim-system VVP_ARGS=+vcd
```

## 17. Ambiente Docker reproduzível

A imagem oficial do UNIC-CASS possui Icarus, Yosys e as ferramentas físicas, mas não
inclui a cross-toolchain RISC-V utilizada pelo firmware. Instalar pacotes em um
contêiner em execução não é persistente. Por isso, `docker/Dockerfile` cria uma
camada derivada:

```text
isaiassh/unic-cass-tools:1.1.0
               ↓ adiciona GCC e binutils bare-metal RISC-V
chipus/unic-cass-tools:1.1.0-riscv
```

Na raiz de `mini-SoC`, pelo WSL, a imagem é construída uma vez:

```bash
docker build \
  -t chipus/unic-cass-tools:1.1.0-riscv \
  docker
```

A seleção permanente nesta máquina fica no `.env` do repositório que inicia o
UNIC-CASS, `~/eda/uniccass-icdesign-tools/.env`:

```makefile
DOCKER_USER=chipus
DOCKER_IMAGE=unic-cass-tools
DOCKER_TAG=1.1.0-riscv
NO_PULL=1
PDK=sky130A
```

Depois disso, `make start` cria contêineres novos a partir da imagem preparada. A
toolchain permanece na imagem mesmo quando o contêiner é descartado. Em outra
máquina, o Dockerfile deve ser reconstruído uma vez; a imagem não fica armazenada no
Git.

Versões validadas no contêiner:

```text
Icarus Verilog 13.0 (devel)
riscv64-unknown-elf-gcc 10.2.0
```

Apesar do prefixo `riscv64`, `-march=rv32i -mabi=ilp32` produz o firmware RV32I de
32 bits esperado pela configuração atual do PicoRV32.

## 18. Encerramento e limitações

Classificação: **SMOKE-PASS didático reproduzível**.

O laboratório agora demonstra, com verificação automática:

1. memória isolada e byte strobes;
2. startup em assembly e pilha;
3. programa bare-metal em C;
4. linkedição pelo mapa de 4 KiB;
5. geração de ELF, BIN e HEX;
6. preload do firmware na memória RTL;
7. execução RV32I no PicoRV32;
8. término determinístico por `tohost`, timeout e código de saída.

O `boot_rom.sv` gerado é uma referência comportamental e não é instanciado nesta
simulação; o sistema atual usa `simple_memory` inicializada por `$readmemh`. O teste
não comprova toda a ISA, uma SRAM física, periféricos, JTAG ou um SoC de produto.
O alinhamento recebido em 2026-10-15 adotou PicoRV32 como base de avanço e priorizou
o ADC. Os próximos testes e a integração seguem [architecture.md](architecture.md);
Croc permanece como referência histórica.

## 19. Checkpoint para avaliação do mentor

O laboratório deve ser avaliado como uma cadeia única, mas cada arquivo possui uma
responsabilidade separada:

| Pergunta | Onde observar |
| --- | --- |
| Qual programa é executado? | `sw/tests/operations/test.c` |
| O que ocorre imediatamente após o reset? | `sw/common/start.S` |
| Onde código, dados e pilha são posicionados? | `sw/common/link.ld` |
| Onde CPU e memória são conectadas? | `rtl/picorv32_system.sv` |
| Como a RAM responde a leituras e escritas? | `rtl/memory/simple_memory.sv` |
| Como o firmware entra na RAM? | `$readmemh` em `sim/tb/tb_picorv32_system.sv` |
| Como o teste decide sucesso ou falha? | `tohost`, `trap` e timeout no testbench |
| Como todas as transformações são reproduzidas? | `Makefile` |
| Como as ferramentas ficam disponíveis no Docker? | `docker/Dockerfile` |

Comando de demonstração normal:

```bash
make test
```

Comando de auditoria, quando for necessário provar a reconstrução de todos os
artefatos:

```bash
make -B test
```

Critérios que o mentor pode revisar:

1. coerência entre `rv32i`, ABI `ilp32` e parâmetros do core;
2. coerência entre `PROGADDR_RESET`, `_start` e origem da RAM;
3. separação entre firmware, RTL sintetizável e testbench;
4. handshake `valid/ready` e byte strobes da memória;
5. condição autochecking de PASS/FAIL e proteção contra loop infinito;
6. reprodutibilidade do ambiente e ausência de produtos gerados no Git;
7. adequação deste baseline para estudar PicoSoC e integrar o ADC ao PicoRV32.

Próxima revisão com o mentor: conferir limites da validação PicoRV32, testes
negativos e contrato CPU–ADC. A adoção do repositório PicoRV32 já foi relatada;
barramento, boot do produto e macro SRAM continuam pendentes de definição ou
qualificação.

## 20. Organização dos três fluxos — 2026-10-19

A entrada continua sendo o Makefile da raiz. Ele inclui `sw/Makefile`, com as
transformações do firmware, e `sim/Makefile`, com compilação RTL e testes.
`rtl/files.f` lista as fontes digitais locais; `sim/filelists/` acrescenta o TB
correspondente. Os caminhos dessas listas assumem a raiz de mini-SoC como diretório
de execução. O core externo é passado explicitamente pelo Makefile.

`sim/run.sh` executa vvp e grava um log por teste em `build/logs/`. Usa `pipefail`
para que `tee` não esconda uma falha do simulador. O `+vcd` continua opcional e os
artefatos ficam em `build/`, não em sim/tb nem em sw/.

`flow/synth/` e `flow/pnr/` reservam as próximas etapas. O fluxo de síntese do SoC
com macros ainda não foi implementado. Não incluir testbenches; selecionar modelos
para simulação e vistas/wrappers equivalentes para síntese, com o mesmo contrato
de portas, latência e reset. A biblioteca Liberty dá suporte ao timing; LEF/GDS
são vistas para a implementação física. Um stub isolado não qualifica um macro.

As instruções dos PDFs orientam essa separação, mas seus exemplos exigem revisão:
startup ROM/RAM deve copiar .data e zerar .bss; o gerador de ROM deve verificar
limites/inicialização; o wrapper ADC deve definir strobes, dado estável, estado
ocupado e sincronização. A reorganização não implementa esses exemplos nem muda
a configuração funcional que já passou.
