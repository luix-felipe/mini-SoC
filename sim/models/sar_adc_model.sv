`timescale 1ns/1ps

// Referencias: sky130_cw_ip/verilog/sarlogic/sarlogic.v, revisao
// O SPICE apresentou valid por um ciclo, 11 ciclos apos iniciar sample.
// sample_code e o estimulo de 10 bits fornecido pelo TB no lugar da entrada analogica.
module sar_adc_model (
    input  logic       clk,
    input  logic       rstn,
    input  logic       en,
    input  logic       cal,
    input  logic [9:0] sample_code,
    output logic       valid,
    output logic [9:0] result
);
    // Hipoteses da versao inicial: reset assincrono ativo baixo, um ciclo
    // de inicializacao e pedidos de um ciclo apenas quando o modelo esta livre.
    localparam integer CONVERSION_CYCLES = 11;
    typedef enum logic [1:0] {INITIALIZE, IDLE, CONVERT, COMPLETE} state_t;
    state_t state;
    integer remaining_cycles;
    logic [9:0] sampled_code;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            state            <= INITIALIZE;
            remaining_cycles <= 0;
            sampled_code     <= 10'b0;
            result           <= 10'b0;
            valid            <= 1'b0;
        end else begin
            if ((^{en, cal}) === 1'bx)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: controle X/Z");
            if (cal)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: calibracao fora do contrato do modelo");
            if (en && state != IDLE)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: pedido fora do estado livre");

            valid <= 1'b0;
            case (state)
                INITIALIZE: state <= IDLE;
                IDLE: begin
                    if (en) begin
                        if ((^sample_code) === 1'bx)
                            $fatal(1, "[FAIL] SAR_ADC_MODEL: amostra X/Z");
                        sampled_code     <= sample_code;
                        remaining_cycles <= CONVERSION_CYCLES;
                        state            <= CONVERT;
                    end
                end
                CONVERT: begin
                    remaining_cycles <= remaining_cycles - 1;
                    if (remaining_cycles == 1) begin
                        result <= sampled_code;
                        valid  <= 1'b1;
                        state  <= COMPLETE;
                    end
                end
                // Esta borda encerra valid e permite ao receptor sincrono
                // capturar o dado apresentado durante o ciclo anterior.
                COMPLETE: state <= IDLE;
                default: $fatal(1, "[FAIL] SAR_ADC_MODEL: estado invalido");
            endcase
        end
    end
endmodule
