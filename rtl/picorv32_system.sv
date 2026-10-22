module picorv32_system (
    input  logic        clk,
    input  logic        resetn,

    output logic        trap,
    output logic        test_done,
    output logic [31:0] test_value
);

    localparam logic [31:0] MEMORY_LIMIT = 32'h0000_1000;
    localparam logic [31:0] TOHOST_ADDR  = 32'h1000_0000;

    // Interface nativa de memória do PicoRV32.
    logic        mem_valid;
    logic        mem_instr;
    logic        mem_ready;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [ 3:0] mem_wstrb;
    logic [31:0] mem_rdata;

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
        .ENABLE_IRQ        (0),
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

        // Interrupções não utilizadas.
        .irq         (32'b0),
        .eoi         (),

        // Trace não utilizado.
        .trace_valid (),
        .trace_data  ()
    );

    // A memória somente recebe valid para sua faixa de endereços.
    assign memory_valid = mem_valid && (mem_addr < MEMORY_LIMIT);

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
            // O registrador tohost responde sem espera adicional.
            mem_ready = mem_valid;
            mem_rdata = test_value;
        end
    end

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
