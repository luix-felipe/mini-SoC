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

    picorv32 #(
        .ENABLE_COUNTERS   (0),
        .ENABLE_COUNTERS64 (0),
        .COMPRESSED_ISA    (0),
        .ENABLE_PCPI       (0),
        .ENABLE_MUL        (0),
        .ENABLE_FAST_MUL   (0),
        .ENABLE_DIV        (0),
`ifdef USE_ADC
        // IRQ 4 externa, com retenção de pedidos de um ciclo.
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
    // Região de dados do periférico, com endereço local de 4 bits.
    assign adc_selected = (mem_addr >= ADC_BASE) && (mem_addr < ADC_LIMIT);
    assign adc_valid = mem_valid && !mem_instr && adc_selected;
`endif

    // Comparacao controlada: por padrao preserva a memoria direta do baseline.
    // A flag seleciona o wrapper, sem mudar CPU, decode, mapa ou firmware.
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

    // Multiplexador da resposta para a CPU.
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

    // Registra o resultado escrito pelo firmware.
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
