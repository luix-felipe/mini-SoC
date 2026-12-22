// CHIPUS: controle de conversão e captura pelo regbank.
// Referências: ensaio SAR tr_sar.sch e contrato local em docs/adc-regbank.md.
module adc_controller (
    input  logic       clk,
    input  logic       resetn,

    // Comando recebido do regbank
    input  logic       start,

    // Interface do SAR ADC
    output logic       sar_en,
    input  logic       sar_valid,
    input  logic [9:0] sar_result,

    // Estado da conversão
    output logic       busy,

    // Atualização dos registradores
    output logic       done_next,
    output logic       done_we,
    output logic [9:0] result_next,
    output logic       result_we
);

    logic conversion_complete;

    // Aceita pedidos quando o ADC está livre.
    assign sar_en = resetn && start && !busy && !sar_valid;

    // Identifica a conclusão de uma conversão ativa.
    assign conversion_complete = resetn && busy && sar_valid;

    // Limpa DONE ao iniciar e seta DONE ao concluir.
    assign done_we = sar_en || conversion_complete;
    assign done_next = conversion_complete;

    // Atualiza a amostra somente na conclusão.
    assign result_next = sar_result;
    assign result_we = conversion_complete;

    // Controla o estado ocupado do ADC.
    always_ff @(posedge clk) begin
        if (!resetn)
            busy <= 1'b0;
        else if (conversion_complete)
            busy <= 1'b0;
        else if (sar_en)
            busy <= 1'b1;
    end

endmodule
