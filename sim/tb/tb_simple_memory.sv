`timescale 1ns/1ps

`ifndef FW_WORD_COUNT
`define FW_WORD_COUNT 80
`endif

// Teste isolado da memória, sem processador ou wrapper.
// O HEX fornece apenas o conteúdo inicial: não executamos instruções.

module tb_simple_memory;

    logic clk    = 1'b0;
    logic resetn = 1'b0;

    // Entradas da memória, controladas pelo testbench.
    logic        valid;
    logic [31:0] addr;
    logic [31:0] wdata;
    logic [ 3:0] wstrb;

    // Saídas da memória, observadas pelo testbench.
    logic        ready;
    logic [31:0] rdata;

    // Resultado de uma leitura concluída.
    logic [31:0] read_value;

    // O Makefile calcula a quantidade de palavras do HEX gerado.
    localparam int FW_WORD_COUNT = `FW_WORD_COUNT;

    // Referência usada nas comparações.
    logic [31:0] expected_words [0:FW_WORD_COUNT-1];

    logic        waiting = 1'b0;
    logic [31:0] held_addr;
    logic [31:0] held_wdata;
    logic [ 3:0] held_wstrb;

    int unsigned completed_reads = 0;

    // Período de 10 ns: frequência de 100 MHz.
    always #5 clk = ~clk;

    // Memória sob teste.
    simple_memory dut (
        .clk    (clk),
        .resetn (resetn),
        .valid  (valid),
        .ready  (ready),
        .addr   (addr),
        .wdata  (wdata),
        .wstrb  (wstrb),
        .rdata  (rdata)
    );

    // Confere o comportamento da interface nas bordas de subida.
    always @(posedge clk) begin
        if (!resetn) begin
            waiting         <= 1'b0;
            completed_reads <= 0;
        end else begin
            // Controles desconhecidos não são aceitos.
            if ((valid !== 1'b0) && (valid !== 1'b1))
                $fatal(1, "[FAIL] PROTOCOLO: valid desconhecido");

            if ((ready !== 1'b0) && (ready !== 1'b1))
                $fatal(1, "[FAIL] PROTOCOLO: ready desconhecido");

            // Neste modelo, não deve haver confirmação sem pedido.
            if (ready && !valid)
                $fatal(1, "[FAIL] PROTOCOLO: ready sem valid");

            // Um pedido que estava esperando deve continuar estável,
            // inclusive na borda que conclui sua transferência.
            if (waiting) begin
                if (valid !== 1'b1)
                    $fatal(1, "[FAIL] PROTOCOLO: pedido retirado antes da conclusao");

                if ((addr  !== held_addr)  ||
                    (wdata !== held_wdata) ||
                    (wstrb !== held_wstrb))
                    $fatal(1, "[FAIL] PROTOCOLO: pedido mudou durante a espera");
            end

            if (valid && !ready) begin
                waiting    <= 1'b1;
                held_addr  <= addr;
                held_wdata <= wdata;
                held_wstrb <= wstrb;
            end else begin
                waiting <= 1'b0;
            end

            if (valid && ready)
                completed_reads <= completed_reads + 1;
        end
    end

    // O driver conduz o pedido. O monitor acima verifica de forma
    // independente se os sinais permanecem estáveis até a confirmação.
    task automatic memory_read (
        input  logic [31:0] address,
        output logic [31:0] data
    );
        begin
            // Apresenta a solicitação na descida do clock.
            @(negedge clk);
            valid = 1'b1;
            addr  = address;
            wdata = 32'b0;
            wstrb = 4'b0000;

            // Mantém a solicitação até uma subida com ready alto.
            do begin
                @(posedge clk);
            end while (ready !== 1'b1);

            // Captura o dado na conclusão da transferência.
            data = rdata;

            $display(
                "[READ ] addr=0x%08x data=0x%08x",
                address,
                data
            );

            // Retira a solicitação após sua conclusão.
            @(negedge clk);
            valid = 1'b0;
            addr  = 32'b0;
        end
    endtask

    // Compara o valor observado com o esperado.
    task automatic check_data (
        input logic [31:0] observed,
        input logic [31:0] expected,
        input string       test_name
    );
        begin
            // !== também considera diferenças envolvendo X/Z.
            if (observed !== expected) begin
                $fatal(
                    1,
                    "[FAIL] %s: observado=0x%08x esperado=0x%08x",
                    test_name,
                    observed,
                    expected
                );
            end

            $display(
                "[PASS] %s: valor=0x%08x",
                test_name,
                observed
            );
        end
    endtask

    // Único cenário: quatro leituras e conferência do handshake.
    initial begin
        valid  = 1'b0;
        addr   = 32'b0;
        wdata  = 32'b0;
        wstrb  = 4'b0000;
        resetn = 1'b0;

        // O mesmo HEX fornece a referência e a carga inicial. Comparar
        // as leituras verifica o caminho da RAM, não a execução do programa.
        $readmemh(
            "build/firmware/firmware.hex",
            expected_words,
            0,
            FW_WORD_COUNT - 1
        );

        $readmemh(
            "build/firmware/firmware.hex",
            dut.memory,
            0,
            FW_WORD_COUNT - 1
        );

        // As quatro palavras utilizadas devem estar conhecidas.
        for (int unsigned index = 0; index < 4; index++) begin
            if ((^expected_words[index]) === 1'bx)
                $fatal(
                    1,
                    "[FAIL] HEX: palavra %0d desconhecida",
                    index
                );
        end

        // Reset inicial também zera o contador do monitor.
        repeat (4) @(posedge clk);

        @(negedge clk);
        resetn = 1'b1;

        // Deixa a interface ociosa antes de iniciar.
        // O monitor verificará que não aparece ready sem valid.
        repeat (2) @(negedge clk);

        $display("[INFO] Iniciando quatro leituras");

        for (int unsigned index = 0; index < 4; index++) begin
            // Endereços em bytes: 0x00, 0x04, 0x08 e 0x0C.
            memory_read(
                index * 32'd4,
                read_value
            );

            check_data(
                read_value,
                expected_words[index],
                $sformatf("leitura %0d", index)
            );

            // memory_read retorna na descida, depois da atualização
            // do contador realizada pelo monitor na subida anterior.
            if (completed_reads !== (index + 1)) begin
                $fatal(
                    1,
                    "[FAIL] PROTOCOLO: conclusoes=%0d esperado=%0d",
                    completed_reads,
                    index + 1
                );
            end
        end

        // Observa ciclos sem novas solicitações.
        repeat (3) @(negedge clk);

        if (completed_reads !== 4)
            $fatal(
                1,
                "[FAIL] PROTOCOLO: contador final=%0d, esperado=4",
                completed_reads
            );

        $display("[PASS] PROTOCOLO: quatro pedidos, quatro conclusoes");
        $display("[PASS] SIMPLE_MEMORY: handshake de leitura verificado");
        $finish;
    end

    // Proteção independente contra travamento.
    initial begin
        repeat (200) @(posedge clk);
        $fatal(1, "[FAIL] SIMPLE_MEMORY: timeout");
    end

endmodule
