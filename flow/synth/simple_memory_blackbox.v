// A síntese lê esta declaração no lugar de rtl/memory/simple_memory.sv.
// O nome e as portas permitem manter a instância u_model em sram_wrapper.
// O Yosys preserva a conexão sem mapear a matriz de 4 KiB em células.
// A pinagem e a latência da SRAM física ainda dependem da macro escolhida.

(* blackbox *)
module simple_memory (
    // No modelo, resetn baixo na subida limpa a resposta e preserva a RAM.
    input  wire        clk,
    input  wire        resetn,
    // O solicitante mantém valid e os campos estáveis até a borda
    // de subida em que valid e ready estão altos fora do reset.
    input  wire        valid,
    output wire        ready,
    // addr está em bytes. O topo já selecionou a faixa da memória.
    input  wire [31:0] addr,
    // wstrb = 0000 seleciona leitura. Cada bit ativo grava um byte
    // de wdata, por exemplo wstrb[0] habilita os bits 7 a 0.
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    // O solicitante amostra rdata na conclusão de uma leitura.
    output wire [31:0] rdata
);

endmodule
