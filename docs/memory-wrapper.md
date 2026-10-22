# Entrega para alinhamento — wrapper de memória nativo

> **2026-10-21 — SMOKE-PASS comportamental.** A macro física de Lucas ainda não
> foi conectada. Esta entrega não congela Wishbone/APB, capacidade final ou boot.

## 1. O que foi construído e por quê

O `sram_wrapper` é um módulo separado que recebe a interface nativa já utilizada
pelo PicoRV32 e instancia a memória comportamental existente. A primeira versão
ensina a conexão de portas e estabelece uma fronteira para a adaptação futura.
Não acrescenta um controlador nem uma latência artificial.

```text
PicoRV32 → decode de endereço → sram_wrapper → simple_memory (4 KiB)
        ← dado + confirmação ←              ←
                 └→ tohost: resultado do firmware observado pelo TB
```

`tohost` é um registrador MMIO do nosso RTL em `0x10000000`, não uma palavra da
SRAM nem uma instrução RISC-V. O startup escreve ali o retorno de `main`;
`test_done/test_value` permitem ao TB conferir sucesso, falha ou timeout.

O decode e o mux de respostas continuam em `picorv32_system.sv`. Não construímos
um novo protocolo, crossbar, ponte APB ou barramento multimaster. O projeto ainda
precisa alinhar a escolha de barramento final com a equipe/Tinoco.

## 2. Arquivos e ordem de leitura

| Arquivo | Responsabilidade |
| --- | --- |
| [sram_wrapper.sv](../rtl/memory/sram_wrapper.sv) | portas nativas e instância `simple_memory u_model` |
| [simple_memory.sv](../rtl/memory/simple_memory.sv) | array de 1024 palavras de 32 bits e atendimento registrado |
| [picorv32_system.sv](../rtl/picorv32_system.sv) | CPU, seleção RAM/tohost e modo opcional com wrapper |
| [tb_sram_wrapper.sv](../sim/tb/tb_sram_wrapper.sv) | driver/monitor de protocolo e teste isolado |
| [tb_picorv32_system.sv](../sim/tb/tb_picorv32_system.sv) | preload e checker do mesmo firmware nos dois modos |
| [sim/Makefile](../sim/Makefile) | receitas de compilação e execução da entrega |
| [sw/Makefile](../sw/Makefile) | startup/C → ELF → BIN → HEX, sem alteração do programa |

Origem: core oficial [PicoRV32](https://github.com/YosysHQ/picorv32), revisão
`ef203c2b0a3fb793280f5114941416c425c5b461`, licença ISC, referenciado diretamente
do clone irmão. A interface vem de seu README, seção Native Memory Interface.
O array/atendimento de `simple_memory` tem como referência o `testbench_ez.v`
upstream; wrapper, driver e monitores são código local comentado. Os conversores
externos do NoX já usados pelo baseline foram preservados; não copiamos CPU/IP.

## 3. Contrato desta implementação comportamental

- Clock único; reset síncrono ativo baixo.
- Uma solicitação por vez: `valid`, endereço em bytes, `wdata` e `wstrb`.
- O solicitante conserva o pedido até uma subida com `valid && ready`.
- `wstrb=0` é leitura; cada bit não zero habilita o byte correspondente.
- A memória registra o dado/resposta após uma subida; o solicitante amostra a
  confirmação na seguinte. O wrapper não modifica essa temporização.
- Reset limpa a resposta, não apaga o array. Não há garantia de desfazer uma
  escrita que já foi atendida antes do reset.
- A faixa é `0..0xfff`; o decode externo precisa selecionar somente essa RAM.
  O wrapper não detecta endereço inválido e o array ignora bits altos.
- No sistema baseline, acesso não mapeado não recebe confirmação; o TB tem
  timeout. A entrega não adiciona exceção de bus ou política de recuperação.

Esses pontos descrevem o modelo atual, não os pinos/tempos da futura macro.
O teste isolado aceita 16 máscaras; a CPU emite o subconjunto correspondente
a byte/meia palavra/palavra. Não significa que toda macro física tenha máscaras.

## 4. Como preservar e comparar o baseline

Sem flag adicional, `picorv32_system` ainda instancia diretamente `simple_memory`.
O alvo `sim-system-wrapper` compila **o mesmo top e testbench** com:

```text
-DUSE_SRAM_WRAPPER
```

`-D` define uma macro de pré-processador; não se refere à macro física de SRAM.
O `ifdef` seleciona `sram_wrapper u_memory` no lugar da memória direta. O TB
acompanha essa seleção ao carregar o HEX:

```text
direto:      dut.u_memory.memory
via wrapper: dut.u_memory.u_model.memory
```

Esses são caminhos hierárquicos da simulação, não portas de carregamento do chip.
ISA, mapa, firmware, pilha, resultado esperado e watchdog permanecem os mesmos.
O arquivo ROM gerado continua sendo referência; não é instanciado nesse caminho.

## 5. Comandos acompanhados

Na raiz de `mini-SoC`, dentro da imagem `chipus/unic-cass-tools:1.1.0-riscv`,
primeiro veja o que será executado, sem criar produtos:

```bash
make -nB test-wrapper
```

`-n` mostra receitas; `-B` inclui produtos já atualizados. Reconheça GCC/objcopy
e conversores na preparação do firmware, Icarus na compilação RTL e vvp na
execução. Nenhum alvo chama síntese/P&R ou instala dependências.

Para uma reconstrução reproduzível, execute então:

```bash
make -B test-wrapper
```

Esse alvo verifica, sequencialmente, memória original, wrapper isolado, firmware
com memória direta e firmware via wrapper. Não use `-j` para estes produtos
compartilhados. Logo depois, confira o retorno:

```bash
echo "exit=$?"
```

Esperamos os quatro testes aprovados, a mensagem final da entrega e `exit=0`.
Alvos individuais: `make sim-wrapper` e `make sim-system-wrapper`. Não dependem
do painel Python, ADC, pyUVM ou de seus modelos experimentais.

Logs de runtime: `build/logs/{memory,wrapper,system,system-wrapper}.log`.
Produtos compilados ficam em `build/`, ignorados pelo Git. Para observar sinais,
`make sim-system-wrapper VVP_ARGS=+vcd` produz
`build/tb_picorv32_system_wrapper.vcd`; não sobrescreve a onda do modo direto.

O teste isolado conserva sinais até a borda de confirmação, compara máscaras,
limites e conteúdo após reset e emenda dois pedidos com `valid` mantido alto.
Conta atendimentos do backend para detectar duplicação no cenário dirigido e
possui watchdog. Isso não é cobertura completa de protocolo/ISA.

## 6. Evidência registrada — 2026-10-21

Execução na branch de desenvolvimento, Docker derivado UNIC-CASS:

```text
make -B test-wrapper
[PASS] SIMPLE_MEMORY: todos os testes passaram
[PASS] SRAM_WRAPPER: checks=21 transacoes=57 mascaras=16 reset=PASS protocolo=PASS
[PASS] PICORV32_SYSTEM: tohost=0x00000001 ciclos=386
[INFO] Backend selecionado: sram_wrapper + simple_memory
[PASS] PICORV32_SYSTEM: tohost=0x00000001 ciclos=386
[PASS] PICORV32_SYSTEM_WRAPPER: firmware aprovado pelo wrapper nativo
[PASS] Entrega wrapper nativo: memoria + wrapper + firmware direto e via wrapper
exit=0
```

Firmware regenerado: 80 palavras/320 bytes, RV32I/ILP32, GCC 10.2.0.
Icarus 13.0 devel. Lint Verilator 5.026 do wrapper com `simple_memory`: saída zero.
O mesmo conjunto foi reexecutado com saída zero na main isolada, sem arquivos
experimentais ADC/pyUVM. Nessa cópia, `IP_CANDIDATES_DIR` apontou explicitamente
para os mesmos clones oficiais, sem copiá-los. No clone normal vale o caminho
padrão `../ip-candidates`.

Também foi compilado o TB isolado com o parâmetro de teste
`-Ptb_sram_wrapper.INJECT_BAD_EXPECTED=1`, sem alterar RTL ou firmware. O MESMO
checker rejeitou `observado=11223344 esperado=11223345` com saída 1. A verificação
externa exigiu esse diagnóstico específico e o código 1: uma ferramenta ausente
ou erro de compilação não seria aceito como teste negativo aprovado.

## 7. Limites e decisões para a reunião com Tinoco

Ainda faltam modelo/pinos/latência/capacidade/máscaras da SRAM de Lucas; a adaptação
real exigirá revisar controlador, preload, decode e linker quando necessário.
Não há macro física, boot de silício, ADC ou pyUVM nesta entrega. DRC/LVS, STA e
signoff da SRAM permanecem atividades separadas. Não sintetizamos a RAM em flops
nem iniciamos uma run física para este teste.

Levar para alinhamento:

1. Confirmar interface nativa nesta primeira entrega versus migração a Wishbone.
2. Confirmar formato da entrega wrapper + modelo real + testes para João.
3. Definir até quando preload atende à demonstração e qual boot será necessário.
4. Priorizar o próximo avanço enquanto Lucas finaliza a macro: interconexão ou ADC.

O PDF de opções recomenda Wishbone e também considera o nativo; é uma sugestão,
não protocolo final já aprovado. Seguimos a separação do Tinoco: software em sw/,
RTL em rtl/, TB/modelos em sim/ e síntese/implementação em flow/. Não promover o
pacote experimental inteiro para demonstrar somente esta conexão de memória.
