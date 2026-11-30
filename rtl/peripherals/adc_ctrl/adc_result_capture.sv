// Integração local CHIPUS.
// Referência de interface: sky130_cw_ip, teste tr_sar.sch.
// Captura result[9:0] quando valid está ativo.
// Hipótese deste exercício: entradas síncronas a clk.

module adc_result_capture (
    input  logic       clk,
    input  logic       resetn,

    input  logic       adc_valid,
    input  logic [9:0] adc_result,

    input  logic       clear_done,

    output logic [9:0] sample,
    output logic       done
);

    // Reset síncrono, ativo em zero.
    always_ff @(posedge clk) begin
        if (!resetn) begin
            sample <= 10'b0;
            done   <= 1'b0;
        end else begin
            if (clear_done)
                done <= 1'b0;

            // A captura tem prioridade sobre a limpeza.
            if (adc_valid) begin
                sample <= adc_result;
                done   <= 1'b1;
            end
        end
    end

endmodule