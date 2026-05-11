`timescale 1ns / 1ps

module sobel_window_3x3 #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240
)(
    input logic clk,
    input logic rst_n,
    input logic stream_valid,
    input logic stream_skip,
    input logic [11:0] stream_pixel,
    input logic stream_sof,
    input logic stream_sol,
    input logic stream_eol,

    output logic window_valid,
    output logic window_has_skip,
    output logic [11:0] p00, p01, p02,
    output logic [11:0] p10, p11, p12,
    output logic [11:0] p20, p21, p22,
    output logic [9:0] window_x,
    output logic [9:0] window_y,
    output logic line_error
);

localparam int X_BITS = $clog2(FRAME_WIDTH);
localparam int Y_BITS = $clog2(FRAME_HEIGHT);

logic [X_BITS-1:0] x_count;
logic [Y_BITS-1:0] y_count;
logic [X_BITS-1:0] curr_x;
logic [Y_BITS-1:0] curr_y;
logic [11:0] pixel_in;
logic [11:0] line_1_pixel;
logic [11:0] line_2_pixel;
logic [11:0] top_d2;
logic [11:0] top_d1;
logic [11:0] mid_d2;
logic [11:0] mid_d1;
logic [11:0] bot_d2;
logic [11:0] bot_d1;
logic skip_in;
logic line_1_skip;
logic line_2_skip;
logic top_skip_d2;
logic top_skip_d1;
logic mid_skip_d2;
logic mid_skip_d1;
logic bot_skip_d2;
logic bot_skip_d1;
logic window_valid_now;
logic line_start_error;
logic line_end_error;
logic [11:0] line_buffer_1 [FRAME_WIDTH-1:0];
logic [11:0] line_buffer_2 [FRAME_WIDTH-1:0];
logic skip_buffer_1 [FRAME_WIDTH-1:0];
logic skip_buffer_2 [FRAME_WIDTH-1:0];

assign curr_x = (stream_sof || stream_sol) ? 0 : x_count;
assign curr_y = stream_sof ? 0 : y_count;
assign pixel_in = stream_skip ? 0 : stream_pixel;
assign skip_in = stream_skip;
assign line_1_pixel = line_buffer_1[curr_x];
assign line_2_pixel = line_buffer_2[curr_x];
assign line_1_skip = skip_buffer_1[curr_x];
assign line_2_skip = skip_buffer_2[curr_x];
assign window_valid_now = stream_valid && (curr_x >= 2) && (curr_y >= 2);
assign line_start_error = stream_sol && !stream_sof && (x_count != 0);
assign line_end_error = stream_eol && (curr_x != FRAME_WIDTH-1);

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        x_count <= 0;
        y_count <= 0;
        top_d2 <= 0;
        top_d1 <= 0;
        mid_d2 <= 0;
        mid_d1 <= 0;
        bot_d2 <= 0;
        bot_d1 <= 0;
        top_skip_d2 <= 0;
        top_skip_d1 <= 0;
        mid_skip_d2 <= 0;
        mid_skip_d1 <= 0;
        bot_skip_d2 <= 0;
        bot_skip_d1 <= 0;
        window_valid <= 0;
        window_has_skip <= 0;
        p00 <= 0;
        p01 <= 0;
        p02 <= 0;
        p10 <= 0;
        p11 <= 0;
        p12 <= 0;
        p20 <= 0;
        p21 <= 0;
        p22 <= 0;
        window_x <= 0;
        window_y <= 0;
        line_error <= 0;

    end else begin
        window_valid <= 0;
        window_has_skip <= 0;
        line_error <= 0;

        if (stream_valid) begin
            if (line_start_error || line_end_error) line_error <= 1;

            line_buffer_1[curr_x] <= pixel_in;
            line_buffer_2[curr_x] <= line_1_pixel;

            skip_buffer_1[curr_x] <= skip_in;
            skip_buffer_2[curr_x] <= line_1_skip;

            p00 <= top_d2;
            p01 <= top_d1;
            p02 <= line_2_pixel;
            p10 <= mid_d2;
            p11 <= mid_d1;
            p12 <= line_1_pixel;
            p20 <= bot_d2;
            p21 <= bot_d1;
            p22 <= pixel_in;

            window_valid <= window_valid_now;
            window_has_skip <= top_skip_d2 || top_skip_d1 || line_2_skip || mid_skip_d2 || mid_skip_d1 || line_1_skip || bot_skip_d2 || bot_skip_d1 || skip_in;

            if (curr_x >= 1) window_x <= curr_x - 1;
            else window_x <= 0;
  

            if (curr_y >= 1) window_y <= curr_y - 1'b1;
            else window_y <= 0;
            

            if (curr_x == 0) begin
                top_d2 <= 0;
                mid_d2 <= 0;
                bot_d2 <= 0;
                top_skip_d2 <= 0;
                mid_skip_d2 <= 0;
                bot_skip_d2 <= 0;

            end else begin
                top_d2 <= top_d1;
                mid_d2 <= mid_d1;
                bot_d2 <= bot_d1;
                top_skip_d2 <= top_skip_d1;
                mid_skip_d2 <= mid_skip_d1;
                bot_skip_d2 <= bot_skip_d1;
            end

            top_d1 <= line_2_pixel;
            mid_d1 <= line_1_pixel;
            bot_d1 <= pixel_in;
            top_skip_d1 <= line_2_skip;
            mid_skip_d1 <= line_1_skip;
            bot_skip_d1 <= skip_in;

            if (stream_eol) begin
                x_count <= 0;

                if (curr_y == FRAME_HEIGHT-1) y_count <= 0;
                else y_count <= curr_y + 1'b1;
             
            end else begin
                x_count <= curr_x + 1'b1;
                y_count <= curr_y;
            end
        end
    end
end

endmodule