`timescale 1ns/1ps

// Teste local CHIPUS. Referencias: docs/adc-tests.md e o contrato do modelo.
// Os codigos representam estimulos variaveis; a conversao para graus Celsius
// depende da especificacao do sensor. Clock compartilhado com o capturador.
module tb_sar_adc_model;
    logic clk = 1'b0;
    logic rstn = 1'b0;
    logic en = 1'b0;
    logic cal = 1'b0;
    logic [9:0] stimulus = 10'b0;
    wire valid;
    wire [9:0] result;
    logic clear_done = 1'b0;
    wire [9:0] captured_sample;
    wire done;
    supply1 vdd;
    supply0 vss;

    // 1000 ns por periodo, como no teste Ngspice de referencia.
    always #500 clk = ~clk;

    sar_adc_wrapper dut (
        .clk(clk), .rstn(rstn), .en(en), .cal(cal),
        .vinp(vss), .vinn(vss),
        .avdd(vdd), .avss(vss), .dvdd(vdd), .dvss(vss),
        .valid(valid), .result(result), .sim_sample_code(stimulus)
    );

    adc_result_capture u_capture (
        .clk(clk), .resetn(rstn),
        .adc_valid(valid), .adc_result(result),
        .clear_done(clear_done), .sample(captured_sample), .done(done)
    );

    integer cycle_count = 0;
    integer due_cycle = -1;
    integer completed = 0;
    logic [9:0] expected_result = 10'b0;
    logic [9:0] expected_capture = 10'b0;
    logic expected_done = 1'b0;

    // Referencia independente: o driver agenda a resposta para 11 bordas apos
    // a aceitacao. O monitor confere valid em TODAS as bordas, inclusive repouso.
    // O capturador observa valid/result anteriores a esta borda, como no RTL.
    always @(posedge clk) begin
        cycle_count = cycle_count + 1;
        if (!rstn) begin
            expected_capture = 10'b0;
            expected_done = 1'b0;
        end else begin
            if (clear_done)
                expected_done = 1'b0;
            if (valid) begin
                expected_capture = result;
                expected_done = 1'b1;
            end
        end

        // Observa as saidas depois das atribuicoes nao bloqueantes.
        #1;
        if (valid !== (rstn && cycle_count == due_cycle))
            $fatal(1, "[FAIL] SAR_ADC_MODEL: valid incorreto no ciclo %0d", cycle_count);
        if (valid) begin
            if (result !== expected_result)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: codigo=%0d esperado=%0d", result, expected_result);
            completed = completed + 1;
            $display("[RESULT] amostra=%0d latencia=11 ciclos", result);
        end
        if (captured_sample !== expected_capture || done !== expected_done)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: captura sample=%0d done=%b", captured_sample, done);
    end

    task automatic start_conversion(input logic [9:0] code);
        @(negedge clk);
        stimulus = code;
        en = 1'b1;
        clear_done = 1'b1;
        expected_result = code;
        // Aqui o XOR tem dois operandos. A máscara inverte só o bit 0
        // da referência para provar que o monitor detecta um valor incorreto.
        if ($test$plusargs("bad_expected"))
            expected_result = code ^ 10'b1;
        // A proxima borda aceita en. A resposta e prevista 11 ciclos depois.
        due_cycle = cycle_count + 1 + 11;
        $display("[REQUEST] amostra=%0d", code);
        @(negedge clk);
        en = 1'b0;
        clear_done = 1'b0;
    endtask

    task automatic finish_conversion(input logic [9:0] code);
        // Varia a entrada durante a conversao para conferir a amostragem inicial.
        stimulus = code ^ 10'h3ff;
        repeat (12) @(negedge clk);
        if (done !== 1'b1 || captured_sample !== code)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: amostra nao entregue ao capturador");
        if (valid !== 1'b0)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: pulso de valid prolongado");
        $display("[CAPTURE] sample=%0d done=%b", captured_sample, done);
    endtask

    task automatic run_conversion(input logic [9:0] code);
        start_conversion(code);
        finish_conversion(code);
    endtask

    logic [9:0] temperature_codes [0:7];
    integer i;
    initial begin
        temperature_codes[0] = 10'd500;
        temperature_codes[1] = 10'd508;
        temperature_codes[2] = 10'd496;
        temperature_codes[3] = 10'd512;
        temperature_codes[4] = 10'd504;
        temperature_codes[5] = 10'd500;
        temperature_codes[6] = 10'd508;
        temperature_codes[7] = 10'd496;

        repeat (3) @(negedge clk);
        if (valid !== 1'b0 || result !== 10'b0 || done !== 1'b0)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: reset inicial");
        rstn = 1'b1;
        // Inclui o ciclo de inicializacao antes do primeiro pedido.
        repeat (3) @(negedge clk);
        $display("[PASS] reset inicial e repouso");

        // Casos negativos usam o mesmo executavel e devem terminar em falha.
        if ($test$plusargs("calibration")) begin
            cal = 1'b1;
            repeat (2) @(negedge clk);
            $fatal(1, "[FAIL] TB: calibracao indevida foi aceita");
        end
        if ($test$plusargs("unknown_code")) begin
            start_conversion(10'bx);
            $fatal(1, "[FAIL] TB: amostra X foi aceita");
        end
        if ($test$plusargs("request_busy")) begin
            start_conversion(10'd100);
            en = 1'b1;
            repeat (2) @(negedge clk);
            $fatal(1, "[FAIL] TB: pedido durante conversao foi aceito");
        end

        for (i = 0; i < 8; i = i + 1)
            run_conversion(temperature_codes[i]);
        $display("[PASS] oito codigos variaveis e entrada alterada durante conversao");
        run_conversion(10'd0);
        run_conversion(10'd1023);
        run_conversion(10'd255);
        $display("[PASS] limites de 10 bits e codigo do ensaio SPICE");

        // Coloca clear_done ativo na borda em que o capturador recebe valid.
        start_conversion(10'd768);
        repeat (11) @(negedge clk);
        clear_done = 1'b1;
        @(negedge clk);
        if (done !== 1'b1 || captured_sample !== 10'd768)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: prioridade da captura");
        clear_done = 1'b0;
        $display("[PASS] captura tem prioridade sobre clear_done");

        // Aborta outro pedido no meio da conversao, entre bordas de clock.
        start_conversion(10'd321);
        repeat (4) @(negedge clk);
        #100;
        rstn = 1'b0;
        due_cycle = -1;
        #1;
        if (valid !== 1'b0 || result !== 10'b0)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: reset assincrono do modelo");
        repeat (3) @(negedge clk);
        rstn = 1'b1;
        repeat (14) @(negedge clk);
        if (done !== 1'b0 || captured_sample !== 10'b0)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: resposta residual apos reset");
        $display("[PASS] reset durante conversao e ausencia de resposta residual");

        run_conversion(10'd511);
        repeat (3) @(negedge clk);
        if (completed != 13)
            $fatal(1, "[FAIL] SAR_ADC_MODEL: conclusoes=%0d esperado=13", completed);
        $display("[PASS] SAR_ADC_MODEL: conversoes=13 latencia=11 valid=1_ciclo captura=PASS reset=PASS");
        $finish;
    end

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/tb_sar_adc_model.vcd");
            $dumpvars(0, tb_sar_adc_model);
        end
    end

    initial begin
        repeat (500) @(posedge clk);
        $fatal(1, "[FAIL] SAR_ADC_MODEL: timeout global");
    end
endmodule
