# Síntese lógica e implementação física

Este diretório corresponde à etapa de hardware após a simulação funcional.

- `synth/`: seleção de fontes, bibliotecas e comandos de síntese lógica;
- `pnr/`: configuração LibreLane/OpenROAD, SDC, floorplan e integração de macros.

As fontes digitais comuns são listadas em `rtl/files.f`; o core vem do clone
oficial. Essa lista sozinha não qualifica o produto para síntese com macros:
é preciso selecionar wrappers e vistas SRAM/ADC correspondentes ao modelo simulado.
Testbenches não entram na síntese. Stubs não substituem Liberty ou outras vistas.

O baseline usa RAM comportamental pequena. Não foi criado um alvo de síntese do
SoC com macro ainda, pois contratos e vistas de memória/ADC estão pendentes.
O experimento anterior, de outro top/configuração, permanece em
`experiments/picorv32-learning/`. Não confundir seus resultados com este sistema.

Produtos futuros devem ir para `build/synth/` e `build/pnr/`, mantendo uma run
por experimento coerente. Nenhuma run física é iniciada pela reorganização.
