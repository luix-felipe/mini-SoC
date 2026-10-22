// CHIPUS: wrapper nativo de memoria, primeira entrega comportamental.
// Referencia: PicoRV32 README (Native Memory Interface) e simple_memory local,
// derivada conceitualmente da memoria de testbench_ez.v upstream.
// Uma solicitacao por vez; a resposta vem da memoria, nao apenas do endereco.
// Ainda NAO instancia macro SRAM: pinos/latencia/mascaras reais dependem de Lucas.
module sram_wrapper (
    input  logic        clk,
    input  logic        resetn,

    input  logic        valid,
    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic [ 3:0] wstrb,

    output logic        ready,
    output logic [31:0] rdata
);

    // Backend atual: 1024 x 32 bits (4 KiB), endereco em bytes.
    // O decode de faixa continua no sistema; o wrapper nao rejeita bits altos.
    // Reset sincrono ativo baixo limpa a interface, mas nao apaga o array.
    // Esta versao apenas conecta portas: nao acrescenta latencia/controlador.
    simple_memory u_model (
        .clk    (clk),
        .resetn (resetn),
        .valid  (valid),
        .ready  (ready),
        .addr   (addr),
        .wdata  (wdata),
        .wstrb  (wstrb),
        .rdata  (rdata)
    );

endmodule
