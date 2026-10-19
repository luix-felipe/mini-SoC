`timescale 1 ns / 1 ps

// O Makefile define este valor a partir do número de linhas do firmware.hex.
// O padrão permite compilar o testbench manualmente, embora nesse caso apenas
// uma palavra seja carregada.
`ifndef FW_WORD_COUNT
`define FW_WORD_COUNT 1
`endif

// Teste integrado: CPU, memória e firmware, com autocheck e timeout.
module tb_picorv32_system;

    logic clk = 1'b0;
    logic resetn = 1'b0;

    logic        trap;
    logic        test_done;
    logic [31:0] test_value;

    always #5 clk = ~clk;

    picorv32_system dut (
        .clk        (clk),
        .resetn     (resetn),
        .trap       (trap),
        .test_done  (test_done),
        .test_value (test_value)
    );

    // Carrega exatamente as palavras presentes no HEX. Isso evita tanto um
    // limite manual desatualizado quanto o aviso de RAM parcialmente preenchida.
    initial begin
        $display(
            "[INFO] Carregando firmware: build/firmware/firmware.hex (%0d palavras)",
            `FW_WORD_COUNT
        );

        $readmemh(
            "build/firmware/firmware.hex",
            dut.u_memory.memory,
            0,
            `FW_WORD_COUNT - 1
        );
    end

    // Reset.
    initial begin
        repeat (10) @(posedge clk);
        @(negedge clk);
        resetn = 1'b1;
    end

    // Waveform opcional.
    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/tb_picorv32_system.vcd");
            $dumpvars(0, tb_picorv32_system);
        end
    end

    integer cycle_count;

    // Monitor autochecking.
    initial begin
        cycle_count = 0;

        // Aguarda a liberação do reset.
        wait (resetn === 1'b1);

        repeat (1000) begin
            @(posedge clk);
            cycle_count = cycle_count + 1;

            if (trap) begin
                $fatal(
                    1,
                    "[FAIL] PICORV32_SYSTEM: trap no ciclo %0d",
                    cycle_count
                );
            end

            if (test_done) begin
                if (test_value !== 32'h0000_0001) begin
                    $fatal(
                        1,
                        "[FAIL] PICORV32_SYSTEM: tohost=0x%08x",
                        test_value
                    );
                end

                $display(
                    "[PASS] PICORV32_SYSTEM: tohost=0x%08x ciclos=%0d",
                    test_value,
                    cycle_count
                );

                $finish;
            end
        end

        $fatal(
            1,
            "[FAIL] PICORV32_SYSTEM: timeout apos %0d ciclos",
            cycle_count
        );
    end

endmodule
