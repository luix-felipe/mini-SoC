# Clock compartilhado de 1 MHz, usado no teste funcional do SoC integrado.
# Restrições das interfaces externas dependem dos contratos das macros.
create_clock -name core_clk -period 1000.0 [get_ports clk]
