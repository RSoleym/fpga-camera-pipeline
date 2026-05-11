`timescale 1ns / 1ps

module snapshot_capture #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240
)(
    input logic clk,
    input logic rst_n,
    input logic start,
    input logic frame_ready,

    output logic [16:0] fb_rd_addr,
    input logic [11:0] fb_rd_data,

    input logic uart_busy,
    input logic uart_done,
    output logic uart_start,
    output logic [7:0] uart_data,
    output logic busy,
    output logic done,
    output logic [16:0] pixel_count
);

localparam int TOTAL_PIXELS = FRAME_WIDTH * FRAME_HEIGHT;

localparam logic [3:0] IDLE = 0;
localparam logic [3:0] READ_PIXEL = 1;
localparam logic [3:0] WAIT_PIXEL_1 = 2;
localparam logic [3:0] WAIT_PIXEL_2 = 3;
localparam logic [3:0] SEND_BYTE_1 = 4;
localparam logic [3:0] WAIT_BYTE_1 = 5;
localparam logic [3:0] SEND_BYTE_2 = 6;
localparam logic [3:0] WAIT_BYTE_2 = 7;
localparam logic [3:0] DONE = 8;

logic [3:0] snap_state;
logic [11:0] pixel_hold;
logic unused_frame_ready;

assign unused_frame_ready = frame_ready;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        snap_state <= IDLE;
        fb_rd_addr <= 0;
        pixel_hold <= 0;
        uart_start <= 0;
        uart_data <= 0;
        busy <= 0;
        done <= 0;
        pixel_count <= 0;

    end else begin
        uart_start <= 0;
        done <= 0;

        case (snap_state)

            IDLE: begin
                busy <= 0;
                fb_rd_addr <= 0;
                pixel_count <= 0;

                if (start) begin
                    busy <= 1;
                    snap_state <= READ_PIXEL;
                end
            end

            READ_PIXEL: begin
                busy <= 1;
                fb_rd_addr <= pixel_count;
                snap_state <= WAIT_PIXEL_1;
            end

            WAIT_PIXEL_1: begin
                busy <= 1;
                snap_state <= WAIT_PIXEL_2;
            end

            WAIT_PIXEL_2: begin
                busy <= 1;
                pixel_hold <= fb_rd_data;
                snap_state <= SEND_BYTE_1;
            end

            SEND_BYTE_1: begin
                busy <= 1;

                if (!uart_busy) begin
                    uart_data <= {4'b0000, pixel_hold[11:8]};
                    uart_start <= 1;
                    snap_state <= WAIT_BYTE_1;
                end
            end

            WAIT_BYTE_1: begin
                busy <= 1;
                if (uart_done) snap_state <= SEND_BYTE_2;
            end

            SEND_BYTE_2: begin
                busy <= 1;

                if (!uart_busy) begin
                    uart_data <= {pixel_hold[7:4], pixel_hold[3:0]};
                    uart_start <= 1;
                    snap_state <= WAIT_BYTE_2;
                end
            end

            WAIT_BYTE_2: begin
                busy <= 1;

                if (uart_done) begin
                    if (pixel_count == TOTAL_PIXELS-1) snap_state <= DONE;
                    else begin
                        pixel_count <= pixel_count + 1'b1;
                        snap_state <= READ_PIXEL;
                    end
                end
            end

            DONE: begin
                busy <= 0;
                done <= 1;
                snap_state <= IDLE;
            end

            default: begin
                snap_state <= IDLE;
                busy <= 0;
                done <= 0;
                uart_start <= 0;
            end

        endcase
    end
end

endmodule
