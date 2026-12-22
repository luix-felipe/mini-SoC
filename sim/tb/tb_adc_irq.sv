`timescale 1ns/1ps

// CHIPUS: execução do firmware de IRQ e verificação de EOI/tohost.
module tb_adc_irq;

    logic clk = 0;
    logic resetn = 0;

    // Código fornecido ao modelo do ADC.
    localparam logic [9:0] SAMPLE_CODE = 10'd500;
    // Neste teste o firmware escreve a própria amostra em tohost.
    // Os 22 zeros à esquerda completam a palavra de 32 bits lida em DOUT.
    localparam logic [31:0] EXPECTED = {22'b0, SAMPLE_CODE};

    wire trap;
    wire test_done;
    wire [31:0] test_value;

    supply1 vdd;
    supply0 vss;

    // Clock de 1 MHz.
    always #500 clk = ~clk;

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
        .sim_sample_code (SAMPLE_CODE)
    );

    // Carrega o firmware na memória.
    initial begin
        $readmemh(
            "build/adc-irq/test.hex",
            dut.u_memory.memory,
            0,
            `FW_WORD_COUNT - 1
        );

        repeat (10) @(negedge clk);
        resetn = 1'b1;
    end

    integer cycles = 0;
    integer irq_count = 0;
    integer handler_count = 0;
    integer return_count = 0;

    logic previous_eoi = 0;

    always @(posedge clk) begin
        if (resetn) begin
            cycles = cycles + 1;

            if (trap)
                $fatal(1, "[FAIL] Processador entrou em trap");

            if (dut.adc_access_error)
                $fatal(1, "[FAIL] Acesso invalido ao ADC");

            // Contamos três eventos distintos. A IRQ pede atendimento,
            // a subida de EOI[4] indica sua entrada e a queda indica o retorno.
            if (dut.adc_irq) begin
                irq_count = irq_count + 1;
                $display("[IRQ] Conversao concluida");
            end

            if (dut.cpu_eoi[4] && !previous_eoi) begin
                handler_count = handler_count + 1;
                $display("[IRQ] Rotina de interrupcao iniciada");
            end

            if (!dut.cpu_eoi[4] && previous_eoi) begin
                return_count = return_count + 1;
                $display("[IRQ] Retorno ao programa principal");
            end

            previous_eoi = dut.cpu_eoi[4];

            // Observa as transações destinadas ao ADC.
            if (dut.adc_valid && dut.mem_ready) begin
                $display(
                    "[BUS] addr=%08h wdata=%08h rdata=%08h wstrb=%b",
                    dut.mem_addr,
                    dut.mem_wdata,
                    dut.mem_rdata,
                    dut.mem_wstrb
                );
            end

            if (test_done) begin
                if (test_value !== EXPECTED ||
                    irq_count != 1 ||
                    handler_count != 1 ||
                    return_count != 1)
                    $fatal(1, "[FAIL] ADC_IRQ");

                $display(
                    "[PASS] ADC_IRQ: amostra=%0d ciclos=%0d",
                    test_value, cycles
                );

                $finish;
            end

            if (cycles >= 2000)
                $fatal(1, "[FAIL] Timeout");
        end
    end

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/adc-irq/tb_adc_irq.vcd");
            $dumpvars(0, tb_adc_irq);
        end
    end

endmodule
