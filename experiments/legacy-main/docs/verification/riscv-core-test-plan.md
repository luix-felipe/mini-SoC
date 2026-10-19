# Plano de testes dos cores RISC-V

**Escopo oficial:** Croc/CVE2 primeiro; Ibex como fallback.

**Atualização — 2026-10-06:** o laboratório didático com um RV32 pequeno foi
concluído. O próximo gate é retornar ao exemplo oficial do Ibex e depois ao Croc.
Isso não altera a seleção oficial de CPU.

## O que os testes provam

| Teste | Prova | Não prova |
| --- | --- | --- |
| Lint/elaboração | sintaxe, dependências e hierarquia | execução correta |
| Smoke funcional | caminho mínimo com firmware e término | cobertura ampla |
| Teste dirigido | comportamento conhecido de uma função | ausência de casos raros |
| Conformidade/co-sim | comportamento ISA contra referência | integração dos periféricos |
| Assertions/formal | propriedades sob hipóteses declaradas | comportamento fora delas |
| Síntese/STA | mapeamento, área e timing na biblioteca | fechamento físico completo |
| Pós-síntese | equivalência prática RTL/netlist | DRC/LVS |

## Situação comprovada

| Gate | Ibex | Croc/CVE2 |
| --- | --- | --- |
| Revisão identificada | `PASS` | `PASS` |
| Elaboração RTL | `PASS`: core com 144 módulos; wrapper com 145 | `PASS`, 211 módulos |
| Firmware mínimo | `SMOKE-PASS` | atividade parcial |
| Término determinístico | `PASS` | `BLOCKED` |
| Conformidade/coverage | não executado | não executado |
| Fluxo físico SKY130 | `CANDIDATE`: segunda execução até GDSII; DRC/LVS/antena e hold aprovados; setup falhou em 2 cantos e slew/capacitância/fanout permanecem abertos | `CANDIDATE`: GDSII, DRC/LVS/antena e setup/hold aprovados; slew, capacitância e fanout abertos |

O top-level mínimo CHIPUS com Ibex passou em reset, fetch, load/store na SRAM,
status MMIO e transmissão UART. O wrapper isolado também percorreu o fluxo
SKY130 até GDSII, mas não atingiu fechamento elétrico.

Ibex Simple System produziu `Hello simple system`, terminou por software e
aposentou 261 instruções. Croc acessou SRAM por JTAG e imprimiu pela UART, mas
entrou em diagnósticos repetidos de instrução ilegal sem o marcador de sucesso.

Na segunda execução física do Ibex, o pior canto de setup foi
`max_ss_100C_1v60`: slack de -1,816531 ns, TNS de -23,537308 ns e 35 caminhos;
`nom_ss` teve uma violação adicional de -0,300858 ns. Hold passou nos nove
cantos. O pior canto teve 6.981 ocorrências de slew, 71 de capacitância e 18 de
fanout. Todos os 35 caminhos do pior canto partem do registrador associado a
`register_file_i.raddr_a_i[1]`; o trecho final contém seis buffers físicos
`clkdlybuf4s25_1` e um buffer de reparo de hold antes de `crash_dump_o[32]`.

O `core_wrap` do Croc também percorreu o fluxo SKY130 até GDSII. Na reexecução
didática, DRC, LVS, antena, setup e hold passaram; permaneceram 5.090
ocorrências de slew, 60 de capacitância e 8 de fanout no pior canto. A análise
rastreou parte importante dos drivers lentos a buffers físicos
`clkdlybuf4s25_1`; isso é uma pendência de implementação, não evidência de erro
funcional no RTL do CVE2.

## Regressão mínima

```bash
make -C mini-SoC/pipe-clean ibex-core
make -C mini-SoC/pipe-clean ibex-wrapper
make -C mini-SoC/pipe-clean ibex-smoke
make -C mini-SoC/pipe-clean croc-smoke
make -C mini-SoC/pipe-clean chipus-soc-smoke
```

`ibex-core` e `ibex-wrapper` funcionam no WSL ou dentro do UNIC-CASS.
`ibex-smoke`, `croc-smoke` e `chipus-soc-smoke` devem ser iniciados no WSL,
pois criam contêineres efêmeros com dependências extras.

## Próximos gates

### A. Laboratório didático concluído

O veículo escolhido foi o [PicoRV32](https://github.com/YosysHQ/picorv32), revisão
`ef203c2b`, agora classificado como `SMOKE-PASS` didático e usado apenas para
aprendizado. Ele implementa RV32; não existe ISA base RISC-V de 8 bits.

Concluído no UNIC-CASS: clone/licença/revisão, leitura do alvo `test_ez`, dry run,
teste upstream, toolchain RV32, compilação e ligação do firmware completo, preload,
execução até `ALL TESTS PASSED.`, inferência de RAM/ROM, testbenches autochecking,
síntese Yosys/SKY130 e um único fluxo LibreLane até GDSII. Setup/hold, antena, XOR,
Magic/KLayout DRC e Netgen LVS passaram; slew, capacitância e fanout permanecem
abertos. Isso encerra o desvio didático, sem selecionar o PicoRV32 para o CHIPUS.

Não criar uma tag/run por etapa. Builds, ondas e bancos de dados são regeneráveis e
devem ficar ignorados; somente comandos, revisões, resultados resumidos e limitações
entram no Git.

### B. Retorno ao projeto

1. refazer o Ibex Simple System pelos comandos oficiais e mapear top, testbench,
   memória, firmware e término;
2. reproduzir e localizar a causa do término bloqueado no smoke do Croc;
3. identificar no Croc/CVE2 os tops, interfaces OBI, SRAM, boot e periféricos;
4. executar `print_config` e testes de periféricos do Croc;
5. classificar warnings de lint e executar equivalência RTL/netlist;
6. adicionar testes Ibex de reset, loads/stores, erro, exceção e interrupção;
7. executar conformidade ISA para a configuração escolhida;
8. comparar cores com mesma ISA, memória, clock e interconexão;
9. revisar constraints com PD e depois investigar setup e limites elétricos;
10. somente após seleção e constraints realistas, planejar fechamento físico.

## Estado de armazenamento e continuidade

- os diretórios `runs/` anteriores de Counter, Ibex e Croc foram removidos após
  ocuparem aproximadamente 10 GiB; as evidências textuais continuam versionadas;
- o run didático atual do PicoRV32 ocupa cerca de 1,4 GiB, está ignorado e pode ser
  removido depois de preservar a documentação e as capturas necessárias;
- a reorganização didática anterior está preservada no commit `7e5a853` e foi removida
  da árvore atual pelo commit `5fec5c8`;
- ao trocar de máquina, verificar `git status -sb`, `git log --oneline -5` e sincronizar
  os commits antes de iniciar novo experimento;
- não tratar conteúdos ignorados em `results/` como evidência portátil.

Resultados detalhados ficam em
[`experiments/riscv-core-qualification/evidence`](../../experiments/riscv-core-qualification/evidence/).
Os relatórios físicos ficam nos diretórios
[`experiments/librelane-ibex/evidence`](../../experiments/librelane-ibex/evidence/)
e
[`experiments/librelane-croc/evidence`](../../experiments/librelane-croc/evidence/).
