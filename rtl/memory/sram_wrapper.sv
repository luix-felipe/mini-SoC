// CHIPUS: wrapper nativo de memoria, primeira entrega comportamental.
// Referencia: PicoRV32 README (Native Memory Interface) e simple_memory local,
// derivada conceitualmente da memoria de testbench_ez.v upstream.
// Uma solicitacao por vez; a resposta vem da memoria, nao apenas do endereco.
// A macro física exigirá adaptar aqui a pinagem, a latência e as máscaras.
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

    // O topo seleciona os endereços de 0 a 0x0FFF. Este wrapper só liga
    // as portas e repassa a resposta sem acrescentar ciclos.
    // Na simulação, u_model usa a matriz de 1024 palavras de simple_memory.sv.
    // Na síntese, flow/synth/system.f fornece a declaração blackbox homônima.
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
