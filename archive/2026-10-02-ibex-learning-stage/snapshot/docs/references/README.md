# Índice de referências do projeto

Este diretório é a localização canônica das referências citadas pelo `AGENTS.md`.

Na revisão de 2026-08-04, uma busca no repositório `uniccass-icdesign-tools` não encontrou os arquivos-fonte abaixo. Por isso, todos permanecem como **pendentes de disponibilização**. Até que sejam adicionados ou que uma localização autorizada seja registrada, agentes não devem declarar que leram ou validaram seu conteúdo.

| Caminho esperado | Finalidade | Estado |
| --- | --- | --- |
| `docs/references/proposta-projeto.pdf` | Escopo oficial, entregas por trilha e cronograma | Pendente |
| `docs/references/Equipe.txt` | Divisão das trilhas | Pendente |
| `docs/references/Fluxo-de-desenvolvimento.txt` | Introdução ao fluxo digital UNIC-CASS | Pendente |
| `docs/references/Fluxo-de-Desenvolvimento(1).txt` | Desenvolvimento, simulação, layout, extração e pós-layout | Pendente |
| `docs/references/Link-para-as-ferramentas-da-UNICASS.txt` | Referência Xschem/Ngspice | Pendente |
| `docs/references/Github-exemplo.txt` | Exemplo externo de RISC-V RTL-to-GDSII | Pendente |
| `docs/references/Exemplo-opensource.pdf` | Exemplo metodológico de fluxo completo | Pendente |

Ao disponibilizar uma referência, atualizar a linha correspondente com, no mínimo:

- estado (`disponível`, `restrito` ou `substituído`);
- origem ou responsável;
- versão/data do documento;
- caminho ou método autorizado de acesso;
- hash do arquivo, quando aplicável.

## Exemplos externos avaliados

| Referência | Uso | Observação |
| --- | --- | --- |
| [EnICS RTL2GDS Demo](https://github.com/enics-labs/rtl2gds-demo) | modelo didático de diretórios e etapas | usa ferramentas Cadence; licença não identificada na raiz, portanto não copiar scripts |
| [soc-gds2-flow](https://github.com/paramsaini87/soc-gds2-flow) | referência de LibreLane 3, SKY130 e hardening por bloco | licença MIT; recebe netlists pré-sintetizadas e pula a síntese Yosys |

Esses repositórios são referências metodológicas, não dependências do projeto.
