// Topo do Mini-SoC. O núcleo compartilha um único caminho para buscar
// instruções, acessar a RAM e ler ou escrever registradores mapeados.
// Referências: PicoRV32, seção Native Memory Interface, e docs/architecture.md.
module picorv32_system (
    input  logic        clk,
    input  logic        resetn,

    output logic        trap,
    output logic        test_done,
    output logic [31:0] test_value
`ifdef USE_ADC
    , input wire adc_vinp
    , input wire adc_vinn
    , inout wire adc_avdd
    , inout wire adc_avss
    , inout wire adc_dvdd
    , inout wire adc_dvss
`ifdef ADC_BEHAVIORAL_MODEL
    , input wire [9:0] sim_sample_code
`endif
`endif
);

    // Endereços em bytes. Cada LIMIT é o primeiro endereço fora da região.
    // O limite da RAM coincide com o topo da pilha em sw/common/link.ld.
    localparam logic [31:0] MEMORY_LIMIT = 32'h0000_1000;
    localparam logic [31:0] TOHOST_ADDR  = 32'h1000_0000;
`ifdef USE_ADC
    localparam logic [31:0] ADC_BASE     = 32'h2000_0000;
    localparam logic [31:0] ADC_LIMIT    = 32'h2000_0010;
`endif

    // Interface nativa de memória do PicoRV32.
    logic        mem_valid;
    logic        mem_instr;
    logic        mem_ready;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [ 3:0] mem_wstrb;
    logic [31:0] mem_rdata;

`ifdef USE_ADC
    // Interface entre o decodificador e o periférico ADC.
    logic        adc_selected;
    logic        adc_valid;
    logic        adc_ready;
    logic [31:0] adc_rdata;
    logic        adc_access_error;
    logic        adc_irq;
    logic [31:0] cpu_eoi;
`endif

    // Interface entre o decodificador e a memória.
    logic        memory_valid;
    logic        memory_ready;
    logic [31:0] memory_rdata;

    // O Makefile fornece o arquivo externo picorv32.v (PICORV32_RTL).
    // picorv32 é o módulo e u_cpu é a instância. Em .porta(sinal),
    // a porta pertence ao núcleo e o sinal pertence a este topo.
    // O firmware usa -march=rv32i, sem as extensões C (instruções
    // comprimidas) e M (multiplicação e divisão).
    picorv32 #(
        .ENABLE_COUNTERS   (0),
        .ENABLE_COUNTERS64 (0),
        .COMPRESSED_ISA    (0),
        .ENABLE_PCPI       (0),
        .ENABLE_MUL        (0),
        .ENABLE_FAST_MUL   (0),
        .ENABLE_DIV        (0),
`ifdef USE_ADC
        // Só o bit 4 fica livre em MASKED_IRQ. LATCHED_IRQ retém o pulso
        // até a CPU atendê-lo, inclusive durante o retorno da IRQ anterior.
        // PROGADDR_IRQ é um endereço em bytes: corresponde a .org 0x10
        // no Assembly. Os registradores q guardam o contexto da interrupção.
        .ENABLE_IRQ        (1),
        .ENABLE_IRQ_QREGS  (1),
        .ENABLE_IRQ_TIMER  (0),
        .MASKED_IRQ        (32'hFFFF_FFEF),
        .LATCHED_IRQ       (32'h0000_0010),
        .PROGADDR_IRQ      (32'h0000_0010),
`else
        .ENABLE_IRQ        (0),
`endif
        .ENABLE_TRACE      (0),
        .PROGADDR_RESET    (32'h0000_0000),
        .STACKADDR         (32'h0000_1000)
    ) u_cpu (
        .clk         (clk),
        .resetn      (resetn),
        .trap        (trap),

        .mem_valid   (mem_valid),
        .mem_instr   (mem_instr),
        .mem_ready   (mem_ready),
        .mem_addr    (mem_addr),
        .mem_wdata   (mem_wdata),
        .mem_wstrb   (mem_wstrb),
        .mem_rdata   (mem_rdata),

        // Look-ahead não utilizado.
        .mem_la_read  (),
        .mem_la_write (),
        .mem_la_addr  (),
        .mem_la_wdata (),
        .mem_la_wstrb (),

        // Coprocessador não utilizado.
        .pcpi_valid  (),
        .pcpi_insn   (),
        .pcpi_rs1    (),
        .pcpi_rs2    (),
        .pcpi_wr     (1'b0),
        .pcpi_rd     (32'b0),
        .pcpi_wait   (1'b0),
        .pcpi_ready  (1'b0),

`ifdef USE_ADC
        // A concatenação coloca adc_irq na posição 4 do vetor de 32 bits.
        // A bancada observa cpu_eoi[4] para delimitar o atendimento.
        .irq         ({27'b0, adc_irq, 4'b0}),
        .eoi         (cpu_eoi),
`else
        .irq         (32'b0),
        .eoi         (),
`endif

        // Trace não utilizado.
        .trace_valid (),
        .trace_data  ()
    );

    // A memória somente recebe valid para sua faixa de endereços.
    assign memory_valid = mem_valid && (mem_addr < MEMORY_LIMIT);

`ifdef USE_ADC
    // mem_instr indica busca de instrução. Somente acessos a dados
    // podem acionar os registradores do ADC.
    assign adc_selected = (mem_addr >= ADC_BASE) && (mem_addr < ADC_LIMIT);
    assign adc_valid = mem_valid && !mem_instr && adc_selected;
`endif

    // O pré-processador mantém uma única instância u_memory. A opção
    // USE_SRAM_WRAPPER insere o wrapper sem mudar os endereços da CPU.
`ifdef USE_SRAM_WRAPPER
    sram_wrapper u_memory (
`else
    simple_memory u_memory (
`endif
        .clk    (clk),
        .resetn (resetn),
        .valid  (memory_valid),
        .ready  (memory_ready),
        .addr   (mem_addr),
        .wdata  (mem_wdata),
        .wstrb  (mem_wstrb),
        .rdata  (memory_rdata)
    );

    // Devolve apenas a resposta do destino selecionado. Sem destino,
    // ready permanece baixo e o pedido pode bloquear até o timeout do TB.
    always_comb begin
        mem_ready = 1'b0;
        mem_rdata = 32'b0;

        if (mem_addr < MEMORY_LIMIT) begin
            mem_ready = memory_ready;
            mem_rdata = memory_rdata;

        end else if (mem_addr == TOHOST_ADDR) begin
            mem_ready = mem_valid;
            mem_rdata = test_value;

`ifdef USE_ADC
        end else if (adc_selected) begin
            mem_ready = adc_ready;
            mem_rdata = adc_rdata;
`endif

        end
    end

`ifdef USE_ADC
    // O banco recebe só o deslocamento: 0x2000_0008 vira 0x8 (DOUT).
    // adc_access_error é observado pelo TB e não gera trap no núcleo.
    adc_peripheral u_adc (
        .clk          (clk),
        .resetn       (resetn),
        .valid        (adc_valid),
        .addr         (mem_addr[3:0]),
        .wdata        (mem_wdata),
        .wstrb        (mem_wstrb),
        .ready        (adc_ready),
        .rdata        (adc_rdata),
        .access_error (adc_access_error),
        .irq          (adc_irq),
        .vinp         (adc_vinp),
        .vinn         (adc_vinn),
        .avdd         (adc_avdd),
        .avss         (adc_avss),
        .dvdd         (adc_dvdd),
        .dvss         (adc_dvss)
`ifdef ADC_BEHAVIORAL_MODEL
        , .sim_sample_code(sim_sample_code)
`endif
    );
`endif

    // tohost comunica o resultado ao testbench. Qualquer byte habilitado
    // ativa test_done e copia a palavra inteira. O valor de sucesso depende
    // do firmware: 1 nas operações e no filtro, a amostra no teste de IRQ.
    always_ff @(posedge clk) begin
        if (!resetn) begin
            test_done  <= 1'b0;
            test_value <= 32'b0;
        end else if (
            mem_valid &&
            mem_addr == TOHOST_ADDR &&
            |mem_wstrb
        ) begin
            test_done  <= 1'b1;
            test_value <= mem_wdata;
        end
    end

endmodule
