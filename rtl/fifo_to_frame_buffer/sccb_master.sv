`timescale 1ns / 1ps

module sccb_master(
    input  logic clk,
    input  logic rst_n,
    input  logic start,
    input  logic [7:0] reg_addr,
    input  logic [7:0] reg_data,

    output logic busy,
    output logic done,
    output logic error,
    output logic sioc,
    output logic ack_fail_addr,
    output logic ack_fail_reg,
    output logic ack_fail_data,

    inout  logic siod
);

localparam logic [7:0] WRITE_ADDR = 8'h42; //Default write
localparam int SIOC_HALF_PERIOD = 1250; // 25 MHz / (2 * 1250) = 10 kHz SIOC

logic [15:0] sioc_count;
logic [2:0]  bit_count;
logic [1:0]  byte_index;
logic [15:0] stop_count;

logic sioc_stop;
logic sioc_rise;
logic sioc_fall;

logic siod_oe;
logic siod_out;
logic [7:0] current_byte;

logic ack_fail_addr_next;
logic ack_fail_reg_next;
logic ack_fail_data_next;

typedef enum logic [3:0] {
    IDLE,
    START,
    SEND_BYTE,
    ACK_WAIT_FALL,
    ACK_WAIT_RISE,
    STOP_WAIT_FALL,
    STOP_WAIT_RISE,
    STOP_RELEASE,
    FINISH
} state_t;

state_t sccb_state;

always_comb begin
    unique case (byte_index)
        0: current_byte = WRITE_ADDR;
        1: current_byte = reg_addr;
        2: current_byte = reg_data;
        default: current_byte = 8'hFF;
    endcase
end

// SIOC clock generator
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sioc_count <= 0;
        sioc <= 1;
        sioc_rise <= 0;
        sioc_fall <= 0;
    end else begin
        sioc_rise <= 0;
        sioc_fall <= 0;

        if (sioc_stop) begin
            sioc_count <= 0;
            sioc <= 1;
        end else begin
            if (sioc_count < SIOC_HALF_PERIOD - 1) begin
                sioc_count <= sioc_count + 1;
            end else begin
                sioc_count <= 0;
                sioc <= ~sioc;

                if (sioc == 0) begin
                    sioc_rise <= 1;
                end else begin
                    sioc_fall <= 1;
                end
            end
        end
    end
end

// SCCB write FSM
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        busy <= 0;
        done <= 0;
        error <= 0;
        bit_count <= 0;
        byte_index <= 0;
        stop_count <= 0;
        sioc_stop <= 1;
        siod_oe <= 0;
        siod_out <= 1;
        ack_fail_addr <= 0;
        ack_fail_reg <= 0;
        ack_fail_data <= 0;
        ack_fail_addr_next <= 0;
        ack_fail_reg_next <= 0;
        ack_fail_data_next <= 0;
        sccb_state <= IDLE;
    end else begin
        done <= 1'b0;

        unique case (sccb_state)
            IDLE: begin
                busy <= 0;
                error <= 0;
                sioc_stop <= 1;
                siod_oe <= 0; //release idle bus high through pull-up
                siod_out <= 1;
                bit_count <= 0;
                byte_index <= 0;
                stop_count <= 0;
                ack_fail_addr <= 0;
                ack_fail_reg <= 0;
                ack_fail_data <= 0;
                ack_fail_addr_next <= 0;
                ack_fail_reg_next <= 0;
                ack_fail_data_next <= 0;

                if (start) begin
                    busy <= 1;
                    sccb_state <= START;
                end
            end

            START: begin //START condition: SIOD goes low while SIOC is high
                sioc_stop <= 0;
                siod_oe <= 1;
                siod_out <= 0;
                sccb_state <= SEND_BYTE;
            end

            SEND_BYTE: begin
                if (sioc_fall) begin //Data only changes on/after SIOC falling edge, while SIOC is low
                    siod_oe <= 1;
                    siod_out <= current_byte[7 - bit_count];
                end

                
                if (sioc_rise) begin //Camera samples while SIOC is high, after each rising edge
                    if (bit_count == 7) begin
                        bit_count <= 0;
                        sccb_state <= ACK_WAIT_FALL;
                    end else begin
                        bit_count <= bit_count + 1;
                    end
                end
            end

            ACK_WAIT_FALL: begin
               if (sioc_fall) begin //Wait until SIOC falls, then release SIOD during the low phase
                    siod_oe <= 0; //release for camera ACK
                    siod_out <= 1;
                    sccb_state <= ACK_WAIT_RISE;
                end
            end

            ACK_WAIT_RISE: begin //On the ACK high clock, camera should pull SIOD low
                if (sioc_rise) begin
                    if (siod != 0) begin
                        unique case (byte_index)
                            0: ack_fail_addr_next <= 1;
                            1: ack_fail_reg_next  <= 1;
                            2: ack_fail_data_next <= 1;
                            default: ;
                        endcase
                    end

                    if (byte_index == 2) begin
                        byte_index <= 0;
                        sccb_state <= STOP_WAIT_FALL;
                    end else begin
                        byte_index <= byte_index + 2'd1;
                        sccb_state <= SEND_BYTE;
                    end
                end
            end

            STOP_WAIT_FALL: begin //Prepare STOP by making sure SIOD is low while SIOC is low
                if (sioc_fall) begin
                    siod_oe <= 1;
                    siod_out <= 0;
                    sccb_state <= STOP_WAIT_RISE;
                end
            end

            STOP_WAIT_RISE: begin //Wait until SIOC is high before raising SIOD
                if (sioc_rise) begin
                    sccb_state <= STOP_RELEASE;
                    stop_count <= 0;
                end
            end

            STOP_RELEASE: begin //STOP condition: SIOD goes high while SIOC is high
                siod_oe <= 1;
                siod_out <= 1;

                if (stop_count < SIOC_HALF_PERIOD - 1) stop_count <= stop_count + 1;
                else begin
                    stop_count <= 0;
                    sioc_stop <= 1;
                    sccb_state <= FINISH;
                end
            end

            FINISH: begin
                busy <= 0;
                done <= 1;
                ack_fail_addr <= ack_fail_addr_next;
                ack_fail_reg <= ack_fail_reg_next;
                ack_fail_data <= ack_fail_data_next;
                error <= ack_fail_addr_next | ack_fail_reg_next | ack_fail_data_next;
                sioc_stop <= 1;
                siod_oe <= 0;
                siod_out <= 1;
                sccb_state <= IDLE;
            end
            
            default: sccb_state <= IDLE;
  
        endcase
    end
end


assign siod = siod_oe ? siod_out : 1'bz; //High during data bits, low during ACK/idle

endmodule
