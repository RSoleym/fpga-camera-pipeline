`timescale 1ns / 1ps

module stream_framebuffer_writer #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240,
    parameter int ADDR_BITS = 17
)(
    input logic clk,
    input logic rst_n,
    input logic stream_valid,
    input logic stream_skip,
    input logic [11:0] stream_pixel,
    input logic stream_sof,
    input logic stream_sol,
    input logic stream_eol,
    input logic frame_error,

    output logic stream_ready,
    output logic wr_en,
    output logic [ADDR_BITS-1:0] wr_addr,
    output logic [11:0] wr_data,
    output logic frame_ready,
    output logic frame_done,
    output logic frame_bad,
    output logic frame_write_active,
    output logic line_error,
    output logic skip_pixel,
    output logic [9:0] debug_x,
    output logic [9:0] debug_y
);

localparam int X_BITS = $clog2(FRAME_WIDTH );
localparam int Y_BITS = $clog2(FRAME_HEIGHT);

logic [X_BITS-1:0] wr_x;
logic [Y_BITS-1:0] wr_y;
logic [X_BITS-1:0] addr_x;
logic [Y_BITS-1:0] addr_y;
logic [ADDR_BITS-1:0] addr_calc;
logic [ADDR_BITS-1:0] line_base_addr;
logic [ADDR_BITS-1:0] addr_base;

logic frame_bad_now;
logic stream_active;
logic line_start_error;
logic line_end_error;
logic line_long_error;
logic range_error;
logic token_error;
logic token_allowed;

assign stream_ready = 1;

assign addr_x = (stream_sof || stream_sol) ? 0 : wr_x;
assign addr_y = stream_sof ? 0 : wr_y;
assign addr_base = stream_sof ? 0 : line_base_addr;
assign addr_calc = addr_base + addr_x;

assign frame_bad_now = frame_error || (frame_bad && !stream_sof);
assign stream_active = frame_write_active || stream_sof;

assign line_start_error = stream_sol && !stream_sof && (wr_x != 0);
assign line_end_error = stream_eol && (addr_x != FRAME_WIDTH-1);
assign line_long_error = (addr_x == FRAME_WIDTH-1) && !stream_eol;
assign range_error = (addr_x >= FRAME_WIDTH) || (addr_y >= FRAME_HEIGHT);
assign token_error = line_start_error || line_end_error || line_long_error || range_error;
assign token_allowed = stream_valid && stream_active && !frame_bad_now && !token_error;

assign debug_x = wr_x;
assign debug_y = wr_y;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_x <= 0;
        wr_y <= 0;
        wr_en <= 0;
        wr_addr <= 0;
        wr_data <= 0;
        frame_ready <= 0;
        frame_done <= 0;
        frame_bad <= 0;
        frame_write_active <= 0;
        line_error <= 0;
        skip_pixel <= 0;
        line_base_addr <= 0;

    end else begin
        wr_en <= 0;
        frame_done <= 0;
        line_error <= 0;
        skip_pixel <= 0;

        if (frame_error) begin
            frame_bad <= 1;
            frame_write_active <= 0;
        end

        if (stream_valid) begin
            if (stream_sof) begin
                wr_x <= 0;
                wr_y <= 0;
                line_base_addr <= 0;
                frame_bad <= frame_error;
                frame_write_active <= !frame_error;
            end

            if (stream_active && token_error && !frame_bad_now) begin
                frame_bad <= 1;
                frame_write_active <= 0;
                line_error <= 1;
            end

            if (token_allowed) begin
                if (!stream_skip) begin
                    wr_en <= 1;
                    wr_addr <= addr_calc;
                    wr_data <= stream_pixel;

                end else begin
                    skip_pixel <= 1;
                end

                if (stream_eol && (addr_x == FRAME_WIDTH-1) && (addr_y == FRAME_HEIGHT-1)) begin
                    frame_ready <= 1;
                    frame_done <= 1;
                    frame_write_active <= 0;
                    frame_bad <= 0;
                end

                if (stream_eol) begin
                    wr_x <= 0;

                    if (addr_y == FRAME_HEIGHT-1) begin
                        wr_y <= 0;
                        line_base_addr <= 0;

                    end else begin
                        wr_y <= addr_y + 1'b1;
                        line_base_addr <= addr_base + FRAME_WIDTH;
                    end

                end else begin
                    wr_x <= addr_x + 1'b1;
                    wr_y <= addr_y;
                end
            end
        end
    end
end

endmodule
