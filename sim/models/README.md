# Modelos de simulação

Este diretório receberá modelos funcionais de SRAM e ADC. Modelo e representação
de síntese deverão respeitar a mesma interface, latência e polaridades.
As listas de fontes selecionarão uma implementação por bloco, evitando módulos
duplicados. Testbenches e modelos exclusivos de simulação não entram na síntese.

O baseline atual ainda usa a memória pequena e sintetizável
`rtl/memory/simple_memory.sv`. Ela permanece em `rtl/files.f` para preservar o
teste validado; não representa a macro SRAM de Lucas. A substituição pelo wrapper
tecnológico será uma mudança funcional separada, com testes próprios.
