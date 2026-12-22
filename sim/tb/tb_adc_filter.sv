`timescale 1ns/1ps

// CHIPUS: estímulos do modelo SAR, resultados em RAM e latência do firmware.
module tb_adc_filter;

    logic clk = 0;
    logic resetn = 0;

    // Códigos digitais de um sensor simulado. Converter para °C exigiria
    // conhecer a curva que relaciona temperatura e tensão de entrada.
    localparam logic [9:0] samples [0:7] = '{
        500, 508, 496, 512, 504, 500, 508, 496
    };

    // Referência independente da soma circular implementada em C.
    // A primeira janela contém 500, 508, 496 e 512, cuja média é 504.
    localparam logic [31:0] expected [0:4] = '{
        504, 505, 503, 506, 502
    };

    logic [9:0] stimulus = samples[0];

    wire trap;
    wire test_done;
    wire [31:0] test_value;

    supply1 vdd;
    supply0 vss;

    // Duas meias fases de 500 ns formam o período comum de 1 µs (1 MHz).
    always #500 clk = ~clk;

    // system-adc.f seleciona o modelo digital. O estímulo chega por
    // sim_sample_code, por isso os pinos analógicos ficam ligados a vss.
    picorv32_system dut (
        .clk             (clk),
        .resetn          (resetn),
        .trap            (trap),
        .test_done       (test_done),
        .test_value      (test_value),
        .adc_vinp        (vss),
        .adc_vinn        (vss),
        .adc_avdd        (vdd),
        .adc_avss        (vss),
        .adc_dvdd        (vdd),
        .adc_dvss        (vss),
        .sim_sample_code (stimulus)
    );

    initial begin
        // A simulação integrada usa a RAM direta. O Makefile define
        // FW_WORD_COUNT pelo tamanho da imagem específica do filtro.
        $readmemh(
            "build/adc-filter/firmware.hex",
            dut.u_memory.memory,
            0,
            `FW_WORD_COUNT - 1
        );

        repeat (10) @(negedge clk);
        resetn = 1;
    end

    integer cycles = 0;
    integer requested = 0;
    integer completed = 0;
    integer processed = 0;
    integer returned = 0;

    integer irq_cycle = 0;
    integer processing_cycles = 0;
    integer max_processing_cycles = 0;

    logic previous_eoi = 0;

    always @(posedge clk) begin
        if (resetn) begin
            cycles++;

            if (trap || dut.adc_access_error)
                $fatal(1, "[FAIL] Erro no SoC");

            // Só aceitamos o pedido seguinte após o processamento anterior.
            // O modelo captura o estímulo atual nesta borda. A atribuição
            // com <= prepara o próximo código depois da captura.
            if (dut.u_adc.sar_en) begin
                if (requested >= 8 || requested != processed)
                    $fatal(1, "[FAIL] Pedido inesperado");

                $display("[ADC] Entrada=%0d", stimulus);

                requested++;

                if (requested < 8)
                    stimulus <= samples[requested];
            end

            // A IRQ coincide com a captura em DOUT. A partir daqui medimos
            // o tempo até a escrita em sample_count, sem o tempo de conversão.
            if (dut.adc_irq) begin
                if (completed >= requested)
                    $fatal(1, "[FAIL] IRQ inesperada");

                if (dut.u_adc.sar_result !== samples[completed])
                    $fatal(1, "[FAIL] Amostra incorreta");

                completed++;
                irq_cycle = cycles;
            end

            // A escrita em sample_count indica processamento concluído.
            if (requested > 0 &&
                dut.mem_valid && dut.mem_ready &&
                (|dut.mem_wstrb) &&
                dut.mem_addr == `COUNT_ADDR) begin

                if (processed >= completed ||
                    dut.mem_wdata != processed + 1)
                    $fatal(1, "[FAIL] Contagem incorreta");

                processed++;
                processing_cycles = cycles - irq_cycle;

                if (processing_cycles > max_processing_cycles)
                    max_processing_cycles = processing_cycles;

                $display(
                    "[CPU] Amostra %0d processada em %0d ciclos",
                    processed, processing_cycles
                );
            end

            // A queda de EOI[4] indica que a CPU encerrou o atendimento.
            if (!dut.cpu_eoi[4] && previous_eoi)
                returned++;

            previous_eoi = dut.cpu_eoi[4];

            if (test_done && test_value != 1)
                $fatal(1, "[FAIL] Firmware: erro=%0d", test_value);

            // Aguarda inclusive o retorno da última interrupção.
            if (test_done && returned == 8) begin

                if (requested != 8 ||
                    completed != 8 ||
                    processed != 8)
                    $fatal(1, "[FAIL] Perda de amostras");

                // sim/Makefile obtém os endereços em bytes com nm no ELF.
                // O deslocamento >> 2 converte cada base em índice de palavra.
                for (int i = 0; i < 8; i++) begin
                    if (dut.u_memory.memory[(`RAW_ADDR >> 2) + i]
                        !== {22'b0, samples[i]})
                        $fatal(1, "[FAIL] Amostra bruta %0d", i);
                end

                if (dut.u_memory.memory[`FILTER_COUNT_ADDR >> 2] != 5)
                    $fatal(1, "[FAIL] Quantidade de medias");

                for (int i = 0; i < 5; i++) begin
                    if (dut.u_memory.memory[(`FILTER_ADDR >> 2) + i]
                        !== expected[i])
                        $fatal(1, "[FAIL] Media %0d", i);

                    $display("[PASS] Media %0d = %0d", i, expected[i]);
                end

                $display("[PASS] Oito amostras processadas");
                $display("[INFO] Maior latencia = %0d ciclos",
                         max_processing_cycles);

                $finish;
            end

            if (cycles >= 10000)
                $fatal(1, "[FAIL] Timeout");
        end
    end

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/adc-filter/tb_adc_filter.vcd");
            $dumpvars(0, tb_adc_filter);
        end
    end

endmodule
