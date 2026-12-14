# Modelos de simulação

Este diretório receberá modelos funcionais de SRAM e ADC. Modelo e representação
de síntese deverão respeitar a mesma interface, latência e polaridades.
As listas de fontes selecionarão uma implementação por bloco, evitando módulos
duplicados. Testbenches e modelos exclusivos de simulação não entram na síntese.

`sar_adc_model.sv` recebe codigos variaveis de dez bits e reproduz a temporizacao
do ensaio SAR descrito em `docs/adc-tests.md`. O wrapper
`rtl/analog/sar_adc_wrapper.sv` o instancia quando `ADC_BEHAVIORAL_MODEL` esta
definido. A porta auxiliar `sim_sample_code` existe somente nesse modo.
`make test-adc-model` verifica o modelo e sua conexao ao capturador.
As regras para pedidos, reset e calibracao desta versao estao na documentacao.

O baseline atual ainda usa a memória pequena e sintetizável
`rtl/memory/simple_memory.sv`. Ela permanece em `rtl/files.f` para preservar o
teste validado; não representa a macro SRAM de Lucas. A substituição pelo wrapper
tecnológico será uma mudança funcional separada, com testes próprios.
