`timescale 1ns / 1ps

module uart_tx #(
    parameter int CLK_FREQ = 25000000,
    parameter int BAUD_RATE = 115200
)(
    input logic clk,
    input logic rst_n,
    input logic tx_start,
    input logic [7:0] tx_data,

    output logic tx,
    output logic busy,
    output logic done
);

localparam int CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

localparam logic [2:0] IDLE = 0;
localparam logic [2:0] START_BIT = 1;
localparam logic [2:0] DATA_BITS = 2;
localparam logic [2:0] STOP_BIT = 3;
localparam logic [2:0] DONE = 4;

logic [2:0] tx_state;
logic [$clog2(CLKS_PER_BIT)-1:0] baud_count;
logic [2:0] bit_index;
logic [7:0] tx_shift;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tx_state <= IDLE;
        baud_count <= 0;
        bit_index <= 0;
        tx_shift <= 0;
        tx <= 1;
        busy <= 0;
        done <= 0;

    end else begin
        done <= 0;

        case (tx_state)

            IDLE: begin
                tx <= 1;
                busy <= 0;
                baud_count <= 0;
                bit_index <= 0;

                if (tx_start) begin
                    tx_shift <= tx_data;
                    busy <= 1;
                    tx_state <= START_BIT;
                end
            end

            START_BIT: begin
                tx <= 0;
                busy <= 1;

                if (baud_count == CLKS_PER_BIT-1) begin
                    baud_count <= 0;
                    tx_state <= DATA_BITS;

                end else baud_count <= baud_count + 1;
            end

            DATA_BITS: begin
                tx <= tx_shift[bit_index];
                busy <= 1;

                if (baud_count == CLKS_PER_BIT-1) begin
                    baud_count <= 0;

                    if (bit_index == 7) begin
                        bit_index <= 0;
                        tx_state <= STOP_BIT;

                    end else bit_index <= bit_index + 1;

                end else baud_count <= baud_count + 1;
                
            end

            STOP_BIT: begin
                tx <= 1;
                busy <= 1;

                if (baud_count == CLKS_PER_BIT-1) begin
                    baud_count <= 0;
                    tx_state <= DONE;
                    
                end else baud_count <= baud_count + 1'b1;
            end

            DONE: begin
                tx <= 1;
                busy <= 0;
                done <= 1;
                tx_state <= IDLE;
            end

            default: begin
                tx_state <= IDLE;
                tx <= 1;
                busy <= 0;
                done <= 0;
            end

        endcase
    end
end

endmodule