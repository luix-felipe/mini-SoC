`timescale 1ns/1ps

// Teste local CHIPUS para adc_result_capture.
// Os valores são estímulos digitais, não conversões analógicas.

module tb_adc_result_capture;

    logic clk = 1'b0;
    logic resetn = 1'b0;

    logic       adc_valid = 1'b0;
    logic [9:0] adc_result = 10'b0;
    logic       clear_done = 1'b0;

    logic [9:0] sample;
    logic       done;

    // Período de 1000 ns: 1 MHz, como no ensaio do SAR.
    always #500 clk = ~clk;

    adc_result_capture dut (
        .clk        (clk),
        .resetn     (resetn),
        .adc_valid  (adc_valid),
        .adc_result (adc_result),
        .clear_done (clear_done),
        .sample     (sample),
        .done       (done)
    );

    // Compara as duas saídas com os valores esperados.
    task automatic check_state (
        input logic [9:0] expected_sample,
        input logic       expected_done,
        input string      test_name
    );
        if ((sample !== expected_sample) ||
            (done !== expected_done)) begin
            $fatal(
                1,
                "[FAIL] %s: sample=%0d esperado=%0d done=%b esperado=%b",
                test_name, sample, expected_sample, done, expected_done
            );
        end

        $display(
            "[PASS] %s: sample=%0d done=%b",
            test_name, sample, done
        );
    endtask

    initial begin
        // O reset síncrono precisa alcançar uma subida do clock.
        repeat (2) @(negedge clk);
        check_state(10'd0, 1'b0, "reset inicial");

        resetn = 1'b1;

        // Mudar o dado sem valid não deve atualizar sample.
        adc_result = 10'd511;
        @(negedge clk);
        check_state(10'd0, 1'b0, "sem captura quando valid=0");

        // Apresenta uma amostra válida por um ciclo.
        adc_valid = 1'b1;
        @(negedge clk);
        check_state(10'd511, 1'b1, "captura da amostra");

        // O pulso termina e o dado de entrada muda.
        // A amostra capturada e done devem permanecer.
        adc_valid  = 1'b0;
        adc_result = 10'd768;
        repeat (2) @(negedge clk);
        check_state(10'd511, 1'b1, "retencao depois do pulso");

        // Reconhece a conclusão, preservando a amostra.
        clear_done = 1'b1;
        @(negedge clk);
        check_state(10'd511, 1'b0, "limpeza somente de done");

        // Captura e limpeza simultâneas: captura tem prioridade.
        adc_valid = 1'b1;
        @(negedge clk);
        check_state(10'd768, 1'b1, "captura tem prioridade");

        adc_valid  = 1'b0;
        clear_done = 1'b0;

        // Confere reset depois que as saídas foram utilizadas.
        resetn = 1'b0;
        @(negedge clk);
        check_state(10'd0, 1'b0, "reset depois da captura");

        $display("[PASS] ADC_RESULT_CAPTURE: todos os testes passaram");
        $finish;
    end

    // Evita simulação infinita.
    initial begin
        repeat (50) @(posedge clk);
        $fatal(1, "[FAIL] ADC_RESULT_CAPTURE: timeout");
    end

endmodule