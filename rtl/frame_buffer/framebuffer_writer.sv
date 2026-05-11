`timescale 1ns / 1ps

module framebuffer_writer #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240,
    parameter int ADDR_BITS = 17
)(
    input logic clk,
    input logic rst_n,
    input logic new_frame,
    input logic line_active,
    input logic pixel_valid,
    input logic [15:0] rgb565_pixel,

    output logic wr_en,
    output logic [ADDR_BITS-1:0] wr_addr,
    output logic [11:0] wr_data,
    output logic frame_ready
);

localparam int X_BITS = $clog2(FRAME_WIDTH + 1);
localparam int Y_BITS = $clog2(FRAME_HEIGHT + 1);

logic [X_BITS-1:0] x_count;
logic [Y_BITS-1:0] y_count;
logic [11:0] rgb444_pixel;
logic line_active_d;
logic line_had_pixel;

logic [ADDR_BITS-1:0] x_addr;
logic [ADDR_BITS-1:0] y_addr;
logic [ADDR_BITS-1:0] wr_addr_calc;

assign rgb444_pixel = {rgb565_pixel[15:12], rgb565_pixel[10:7], rgb565_pixel[4:1]};

assign x_addr = x_count;
assign y_addr = y_count;
assign wr_addr_calc = (y_addr << 8) + (y_addr << 6) + x_addr; // y * 320 + x

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_en <= 0;
        wr_addr <= 0;
        wr_data <= 0;
        frame_ready <= 0;

        x_count <= 0;
        y_count <= 0;
        line_active_d <= 0;
        line_had_pixel <= 0;

    end else begin
        wr_en <= 0;
        line_active_d <= line_active;

        if (new_frame) begin
            // Start writing the next camera frame at the top-left of RAM.
            x_count <= 0;
            y_count <= 0;
            line_had_pixel <= 0;

            // Do NOT clear frame_ready here.
            // Once VGA has permission to display the framebuffer, keep it on.

        end else begin
            // New HREF line: restart x at the beginning of the framebuffer row.
            if (line_active && !line_active_d) begin
                x_count <= 0;
                line_had_pixel <= 0;
            end

            // End of HREF line: move to the next framebuffer row.
            // This prevents row drift/diagonal skew if the sensor gives a few extra/missing pixels.
            if (line_active_d && !line_active) begin
                x_count <= 0;
                line_had_pixel <= 0;

                if (line_had_pixel && (y_count < FRAME_HEIGHT)) begin
                    y_count <= y_count + 1'b1;
                end
            end

            // Write only the first 320 pixels of each valid camera line.
            // Extra pixels are ignored instead of pushing the next line sideways.
            if (pixel_valid && (x_count < FRAME_WIDTH) && (y_count < FRAME_HEIGHT)) begin
                wr_en <= 1;
                wr_addr <= wr_addr_calc;
                wr_data <= rgb444_pixel;
                frame_ready <= 1;

                x_count <= x_count + 1'b1;
                line_had_pixel <= 1;
            end
        end
    end
end

endmodule
