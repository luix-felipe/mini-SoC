# Restrições didáticas do top picorv32_axi.
#
# A partir de S8, este arquivo torna explícitas as hipóteses usadas pelo SDC
# genérico em S6:
# clock de 50 ns, 0,25 ns de incerteza, transição de clock de 0,15 ns,
# atraso externo de 20% do período (10 ns), derating de 5% e a célula
# inversora do PDK como driver externo. Isso permite comparar os dois runs
# sem alterar simultaneamente a meta de timing.

# Clock principal: 50 ns correspondem a 20 MHz.
create_clock \
  -name clk \
  -period 50.0 \
  [get_ports clk]

# Margens do clock antes de existir uma árvore física de clock.
set_clock_uncertainty 0.25 [get_clocks clk]
set_clock_transition 0.15 [get_clocks clk]

# Entradas síncronas do wrapper AXI/PCPI.
# resetn é síncrono no PicoRV32 e, por isso, não é declarado false path.
set input_ports [get_ports {
  resetn
  mem_axi_awready
  mem_axi_wready
  mem_axi_bvalid
  mem_axi_arready
  mem_axi_rvalid
  mem_axi_rdata[*]
  pcpi_wr
  pcpi_rd[*]
  pcpi_wait
  pcpi_ready
  irq[*]
}]

# O ambiente externo apresenta as entradas 10 ns após a borda. A ausência de
# -min/-max preserva o comportamento do fallback, aplicando o valor às duas análises.
set_input_delay 10.0 \
  -clock [get_clocks clk] \
  $input_ports

# Modelo da célula externa que dirige as entradas e o clock.
set_driving_cell \
  -lib_cell sky130_fd_sc_hd__inv_2 \
  -pin Y \
  $input_ports
set_driving_cell \
  -lib_cell sky130_fd_sc_hd__inv_2 \
  -pin Y \
  [get_ports clk]

# O ambiente externo reserva 10 ns para receber todas as saídas.
set_output_delay 10.0 \
  -clock [get_clocks clk] \
  [all_outputs]

# 33,442 fF do PDK equivalem a 0,033442 pF nas unidades usadas pelo STA.
set_load 0.033442 [all_outputs]

# Limites elétricos herdados da configuração sky130_fd_sc_hd.
set_max_transition 0.75 [current_design]
set_max_capacitance 0.20 [current_design]
set_max_fanout 10 [current_design]

# Mesma margem sistemática do fallback: atrasos mínimos ×0,95 e máximos ×1,05.
set_timing_derate -early 0.95
set_timing_derate -late 1.05

# O LibreLane solicita clock ideal antes do CTS e propagado depois que a árvore
# física existe. Respeitar essa variável evita modelar o fanout bruto do clock como
# se ele já fosse uma árvore construída.
if { [info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] && \
     $::env(OPENLANE_SDC_IDEAL_CLOCKS) } {
  unset_propagated_clock [all_clocks]
} else {
  set_propagated_clock [all_clocks]
}
