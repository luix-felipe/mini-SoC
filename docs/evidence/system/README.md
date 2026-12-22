# Evidências do sistema integrado

## Simulação funcional de 20/12/2026

O teste de IRQ retornou `tohost=500`, 809 ciclos e código de saída zero.
Na waveform, a solicitação foi aceita no ciclo 35, o resultado capturado
no ciclo 47, a IRQ atendida no ciclo 53 e DOUT lido no ciclo 90. O atendimento
foi concluído no ciclo 97.

O firmware de média móvel recebeu 500, 508, 496, 512, 504, 500, 508 e 496.
A janela de quatro amostras produziu 504, 505, 503, 506 e 502. A tabela de tempos
foi obtida da waveform da execução de 20/12, observando as bordas de subida
de clock e as transações concluídas. [CSV das medições](2026-12-20/adc-filter-tempos.csv)

| Indicador | Resultado |
| --- | --- |
| Clock comum | 1 MHz |
| Amostras e interrupções concluídas | 8/8 |
| Médias corretas | 5/5 |
| Maior latência IRQ → processamento | 517 ciclos (517 µs) |
| Maior intervalo entre aceitações | 563 ciclos (563 µs) |

A solicitação da próxima conversão ocorre após o processamento da anterior.
Essas medições representam a aquisição por demanda exercitada no testbench.

## Regressão de 21/12/2026

A reorganização foi validada com `make -B test-all` no WSL, com código de saída
zero. Os firmwares foram recompilados e a geração do SystemRDL foi repetida.
A regressão reproduziu os resultados funcionais do dia anterior.

- [Resumo da regressão](2026-12-21/regressao-resumo.log)
- [Regbank isolado](2026-12-21/adc-regbank.log)
- [Interrupção integrada](2026-12-21/adc-irq.log)
- [Média móvel](2026-12-21/adc-filter.log)

## Síntese lógica de 20/12/2026

`make synth` passou no contêiner UNIC-CASS, com Yosys 0.44 e Liberty
`sky130_fd_sc_hd__tt_025C_1v80.lib`. Uma instância de `sar_10b` e uma de
`simple_memory` foram preservadas.

- [Estatísticas genéricas](../synthesis/2026-12-20/stat-generic.rpt)
- [Estatísticas SKY130 e área digital](../synthesis/2026-12-20/stat-sky130.rpt)
- [Verificação da netlist mapeada](../synthesis/2026-12-20/check-netlist.log)
- [Lista de exclusões do PDK](../synthesis/2026-12-20/excluded-cells.txt)

A netlist e as waveforms originais permanecem em `build/`. Os hashes registram
os artefatos de origem da execução do dia 20. [Hashes dos artefatos](2026-12-20/artefatos.sha256)
Para regenerar os VCD, use `make sim-adc-irq SIM_ARGS=+vcd` e
`make sim-adc-filter SIM_ARGS=+vcd`. Para gerar novamente a netlist, consulte
[flow/README.md](../../../flow/README.md).
