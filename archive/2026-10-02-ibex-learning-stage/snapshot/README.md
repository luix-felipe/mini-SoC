# CHIPUS Mini-SoC

O repositório segue uma organização inspirada no `rtl2gds-demo`, adaptada às
ferramentas abertas do UNIC-CASS. Os clones externos permanecem em
`../ip-candidates/` e não são copiados para este Git.

## Estrutura

- `apps/` — firmware executado nos cores RISC-V;
- `sourcecode/rtl/` — RTL autoral e wrappers;
- `sourcecode/tb/` — testbenches;
- `inputs/` — configurações, constraints e ordem de pinos;
- `scripts/` — setup, preparação de fontes e simulação;
- `libraries/` — referências ao PDK e às bibliotecas externas;
- `mem_gen/` — geração de imagens de ROM/RAM;
- `workspace/` — intermediários descartáveis, ignorados pelo Git;
- `reports/`, `export/` e `dbs/` — relatórios, entregáveis e bancos gerados;
- `experiments/` — experimentos já executados e suas evidências;
- `docs/` — decisões e documentação do projeto.

## Ferramentas

O fluxo preserva Verilator/Icarus para simulação, Yosys para síntese e
LibreLane/OpenROAD para implementação física em `sky130A` com
`sky130_fd_sc_hd`. FuseSoC e Bender continuam responsáveis por resolver e
ordenar as fontes dos candidatos Ibex e Croc.

Arquivos gerados nunca devem ser misturados com `sourcecode/`.
