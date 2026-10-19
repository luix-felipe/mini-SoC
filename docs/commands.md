# Comandos do CHIPUS — guia de uso e leitura

> Organização em 2026-10-19, inspirada no
> [RV32-multicycle](https://github.com/cmosuea-arch/RV32-multicycle), especialmente
> seu Makefile comentado, ajuda e separação entre bancada, integração e regressão.
> Código de automação local; não copiamos RTL, instalador ou arquitetura da referência.
> Painel disponível na branch `feature/soc-integration-bringup`; a documentação
> global pode estar em main antes dos comandos serem promovidos.

## 1. Onde executar e por onde começar

Na raiz de `mini-SoC`, dentro do Docker `chipus/unic-cass-tools:1.1.0-riscv`:

```bash
make help
make doctor
make list
```

Execute um comando por vez. `make` sozinho apenas mostra ajuda: não instala,
simula nem sintetiza. O Makefile impede paralelismo de suas receitas; o executor
também impede duas rodadas públicas simultâneas. Não use `clean` enquanto roda um teste.

- `help`: ajuda obtida das descrições `##` no Makefile, não de uma lista duplicada.
- `doctor`: verifica ferramentas, versões e fontes externas, sem instalar nada.
- `list`: catálogo das bancadas realmente disponíveis, não dos blocos internos da CPU.

Perfis adicionais: `make doctor PROFILE=dv` inclui pyUVM/cocotb e Verilator;
`PROFILE=all` acrescenta Yosys. Esses perfis não qualificam PDK, macros ou ISA.
Se faltar compilador, não reutilize um HEX antigo como prova de compilação nova.

## 2. Escolher a atividade

| Comando | O que executa | Critério |
| --- | --- | --- |
| `make tb TB=tb_simple_memory` | RAM isolada do laboratório | palavra, bytes e último endereço |
| `make tb TB=tb_chipus_bus` | subsystem sem CPU | SRAM/ADC propostos, erros e handshake |
| `make tb TB=tb_picorv32_system` | sistema original | firmware de operações, tohost=1 |
| `make tb TB=tb_chipus_soc` | integração nova | firmware e quatro amostras do modelo ADC |
| `make tb TB=scenarios` | cenários negativos | reset, trap, fault, timeout e checker deliberadamente reprovado |
| `make unit` | memory + bus | somente blocos locais, não ALU/decoder PicoRV32 |
| `make integration` | baseline + soc + scenarios | CPU/firmware e negativos |
| `make smoke` | memory + baseline | verificação rápida de continuidade |
| `make run` | soc | mesmo teste de `tb_chipus_soc` |
| `make wave` | soc com +vcd | mesmo autocheck e build/integration/soc.vcd |
| `make lint` | Verilator no top digital | código de saída zero, sem executar firmware |
| `make regression` | unit + integration + pyUVM + lint | sete etapas do catálogo; todas aprovadas |
| `make synth` | síntese genérica digital | hierarquia/check sem problemas; sem macros/PDK |
| `make check-cli` | testes Python da automação | oito testes, sem ferramentas EDA |

`make firmware` continua produzindo o firmware ORIGINAL em `build/firmware/`.
Para o novo sistema: `make firmware-integration`, saída em `build/integration/`.
`make run` prepara automaticamente a imagem nova antes da simulação.

Recompilar todas as entradas: `make run REBUILD=1` ou `make regression REBUILD=1`.
Ao trocar de host para Docker (ou outra imagem), use REBUILD=1: vvp e pacotes Python
podem conter caminhos/binários específicos do ambiente. A arquitetura não muda.

## 3. pyUVM e ambiente

O pyUVM não é instalado por `regression`. Uma vez no mesmo Docker:

```bash
make setup-dv
make doctor PROFILE=dv
make regression
```

`setup-dv` instala somente em `build/dv-python/`, com versões fixadas no arquivo
`sim/pyuvm/requirements.txt`. Não modifica o Python global. Ao apagar build/ ou
mudar versão de Python, prepare os pacotes novamente nesse ambiente.
`make test-pyuvm` executa apenas o DV; `make tb TB=pyuvm` também registra resumo.
Não executamos o instalador Ubuntu 24.04 do projeto de referência no UNIC-CASS.

## 4. Como seguir os caminhos sem decorar scripts

Exemplo de `make run`:

```text
Makefile: alvo run
    -> sim/manage.py: seleciona soc em sim/tests.json
        -> make sim-integration
            -> sim/integration.mk: compila firmware e RTL
                -> sim/run.sh: executa vvp e salva runtime
                    -> sim/tb/tb_chipus_soc.sv: verifica o hardware
```

O Python não recria as flags nem decide quais fontes sintetizar. As receitas
continuam nos arquivos conhecidos:

- `sw/Makefile`: objetos/ELF/BIN/HEX/ROM do baseline;
- `sim/Makefile`: simulações do baseline;
- `sim/integration.mk`: firmware/testes novos, pyUVM, lint e síntese genérica;
- `rtl/files.f`, `rtl/integration.f`: entradas RTL;
- `sim/tests.json`: nomes, grupos, alvo e marcadores esperados por teste.

Para apenas revelar comandos:

```bash
make -n run
python3 sim/manage.py run --test soc --plan
make -n sim-integration
```

O primeiro mostra a chamada do painel, o segundo a receita selecionada, e o
terceiro os comandos de ferramentas. `make -nB sim-integration` mostra também
as etapas que já estão atualizadas, sem reconstruí-las.

## 5. Logs, evidência e falhas

Para os novos comandos do painel:

- `build/logs/<nome>.command.log`: comando completo, compilação e runtime;
- `build/summary.json`: seleção, resultado por etapa, retornos, tempo, hashes das
  fontes LOCAIS e etapas não executadas após falha. É sempre a última rodada;
- `build/logs/memory.log`, `system.log` etc.: runtime das receitas antigas;
- `build/pyuvm-{bus,cpu}/results.xml`: resultados dos dois testes pyUVM.

O executor exige retorno zero E os marcadores daquele teste. Para lint, o critério
é o retorno da ferramenta. Para o exemplo upstream-ez, o critério é apenas execução
com saída de fetch: ele não tem autocheck funcional. Esses alcances estão no catálogo.
O script de cenários reconhece o FAIL deliberado pelo diagnóstico específico.
Uma ferramenta ausente, timeout ou compilação falha não vira PASS de teste negativo.

Pare na primeira falha e leia o log da etapa indicada; não há tentativas de corrigir
RTL ou instalar dependências automaticamente. O limite por etapa é 180 segundos,
além dos watchdogs/limites internos dos testes. Uma rodada nova substitui o resumo,
e substitui os logs das etapas que executar; não cria milhares de diretórios.

`make clean` continua removendo somente build/. Não arquiva automaticamente saídas
como a referência externa: queremos controlar espaço. Preserve evidências curtas
na documentação antes de limpar. Esta reorganização não executa clean.

## 6. Compatibilidade e limites

Os alvos anteriores continuam: `make test` é SÓ o baseline; `make test-all` inclui
integração SV, mas NÃO pyUVM/lint. Não renomeamos testes, módulos, clock/reset, mapa,
ISA, contratos SRAM/ADC ou produtos gerados.

O painel não importa a CPU multiciclo da referência, suas instruções CRC, seu mapa
de memória nem seus números de testes/cobertura. Mantém PicoRV32 e sw/rtl/sim/flow
do Tinoco. Macros reais SRAM/ADC, boot de produto e signoff continuam pendentes.
Ver [integration.md](integration.md) para contratos, responsáveis e evidências.

## 7. Validação desta organização — 2026-10-19

No Docker derivado UNIC-CASS: `doctor PROFILE=all`, os oito testes de
`check-cli`, `unit`, `integration`, `smoke`, `run`, `wave` e `synth` passaram.
`regression REBUILD=1` terminou com **7/7 etapas PASS**, sem etapas não executadas.
O baseline manteve 386 ciclos e a integração manteve 8516 ciclos/quatro amostras.
Os dois testes pyUVM e o lint também passaram, pelos mesmos critérios anteriores.

Verificações negativas da automação: VVP=false causou FAIL no resumo e saída não
zero; compilador inexistente reprovou doctor; nome de bancada desconhecido foi
rejeitado. Ao final, uma regressão positiva substituiu o resumo de falha deliberada.
Nenhum RTL, firmware, TB, mapa de memória, clone upstream ou macro foi alterado.
Não executamos limpeza, instalação, arquivo de rodadas ou implementação física.
