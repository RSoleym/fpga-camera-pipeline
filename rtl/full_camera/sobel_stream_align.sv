`timescale 1ns / 1ps

module sobel_stream_align #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240
)(
    input logic clk,
    input logic rst_n,

    input logic stream_valid,
    input logic stream_sof,

    input logic sobel_valid,
    input logic [11:0] sobel_pixel,

    output logic sobel_stream_valid,
    output logic sobel_stream_skip,
    output logic [11:0] sobel_stream_pixel,
    output logic sobel_stream_sof,
    output logic sobel_stream_sol,
    output logic sobel_stream_eol,

    output logic frame_done,
    output logic debug_frame_pending
);

localparam logic [2:0] IDLE = 0;
localparam logic [2:0] TOP_BORDER = 1;
localparam logic [2:0] LEFT_BORDER = 2;
localparam logic [2:0] INNER_PIXELS = 3;
localparam logic [2:0] RIGHT_BORDER = 4;
localparam logic [2:0] BOTTOM_BORDER = 5;

localparam int X_BITS = $clog2(FRAME_WIDTH);
localparam int Y_BITS = $clog2(FRAME_HEIGHT);

logic [2:0] align_state;

logic [X_BITS-1:0] x_count;
logic [Y_BITS-1:0] y_count;

logic frame_pending;
logic frame_start_seen;
logic next_frame_waiting;

assign frame_start_seen = stream_valid && stream_sof;
assign next_frame_waiting = frame_pending || (frame_start_seen && (align_state != IDLE));
assign debug_frame_pending = frame_pending;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        align_state <= IDLE;
        x_count <= 0;
        y_count <= 0;
        frame_pending <= 0;

        sobel_stream_valid <= 0;
        sobel_stream_skip <= 0;
        sobel_stream_pixel <= 0;
        sobel_stream_sof <= 0;
        sobel_stream_sol <= 0;
        sobel_stream_eol <= 0;

        frame_done <= 0;

    end else begin
        sobel_stream_valid <= 0;
        sobel_stream_skip <= 0;
        sobel_stream_pixel <= 0;
        sobel_stream_sof <= 0;
        sobel_stream_sol <= 0;
        sobel_stream_eol <= 0;

        frame_done <= 0;

        if (frame_start_seen && (align_state != IDLE)) begin
            frame_pending <= 1;
        end

        case (align_state)

            IDLE: begin
                if (frame_start_seen) begin
                    align_state <= TOP_BORDER;
                    x_count <= 0;
                    y_count <= 0;
                    frame_pending <= 0;
                end
            end

            TOP_BORDER: begin
                sobel_stream_valid <= 1;
                sobel_stream_skip <= 0;
                sobel_stream_pixel <= 12'h000;
                sobel_stream_sof <= (x_count == 0);
                sobel_stream_sol <= (x_count == 0);
                sobel_stream_eol <= (x_count == FRAME_WIDTH-1);

                if (x_count == FRAME_WIDTH-1) begin
                    x_count <= 0;
                    y_count <= 1;
                    align_state <= LEFT_BORDER;

                end else begin
                    x_count <= x_count + 1'b1;
                end
            end

            LEFT_BORDER: begin
                sobel_stream_valid <= 1;
                sobel_stream_skip <= 0;
                sobel_stream_pixel <= 12'h000;
                sobel_stream_sof <= 0;
                sobel_stream_sol <= 1;
                sobel_stream_eol <= 0;

                x_count <= 1;
                align_state <= INNER_PIXELS;
            end

            INNER_PIXELS: begin
                if (sobel_valid) begin
                    sobel_stream_valid <= 1;
                    sobel_stream_skip <= 0;
                    sobel_stream_pixel <= sobel_pixel;
                    sobel_stream_sof <= 0;
                    sobel_stream_sol <= 0;
                    sobel_stream_eol <= 0;

                    if (x_count == FRAME_WIDTH-2) begin
                        x_count <= FRAME_WIDTH-1;
                        align_state <= RIGHT_BORDER;

                    end else begin
                        x_count <= x_count + 1'b1;
                    end
                end
            end

            RIGHT_BORDER: begin
                sobel_stream_valid <= 1;
                sobel_stream_skip <= 0;
                sobel_stream_pixel <= 12'h000;
                sobel_stream_sof <= 0;
                sobel_stream_sol <= 0;
                sobel_stream_eol <= 1;

                if (y_count == FRAME_HEIGHT-2) begin
                    x_count <= 0;
                    y_count <= FRAME_HEIGHT-1;
                    align_state <= BOTTOM_BORDER;

                end else begin
                    x_count <= 0;
                    y_count <= y_count + 1'b1;
                    align_state <= LEFT_BORDER;
                end
            end

            BOTTOM_BORDER: begin
                sobel_stream_valid <= 1;
                sobel_stream_skip <= 0;
                sobel_stream_pixel <= 12'h000;
                sobel_stream_sof <= 0;
                sobel_stream_sol <= (x_count == 0);
                sobel_stream_eol <= (x_count == FRAME_WIDTH-1);

                if (x_count == FRAME_WIDTH-1) begin
                    frame_done <= 1;
                    x_count <= 0;
                    y_count <= 0;

                    if (next_frame_waiting) begin
                        align_state <= TOP_BORDER;
                        frame_pending <= 0;

                    end else begin
                        align_state <= IDLE;
                    end

                end else begin
                    x_count <= x_count + 1'b1;
                end
            end

            default: begin
                align_state <= IDLE;
                x_count <= 0;
                y_count <= 0;
            end

        endcase
    end
end

endmodule