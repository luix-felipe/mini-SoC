# Conversão do firmware

Os scripts já usados continuam em sua origem rastreável:

- `ip-candidates/socs/nox/sw/bootloader/scripts/freedom-bin2hex.py`: BIN → HEX;
- `ip-candidates/socs/nox/sw/bootloader/scripts/gen_rom.py`: HEX → ROM SystemVerilog.

`sw/Makefile` referencia esses arquivos por `NOX_SCRIPTS`; não há cópia local.
O script de exemplo do PDF possui outra interface e não deve ser trocado sem teste.

O HEX é o conteúdo que o testbench carrega. A ROM gerada continua como referência;
ela não é instanciada no baseline. Mover pastas não define o boot do chip.
