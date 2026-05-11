`timescale 1ns / 1ps

module framebuffer_reader #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240,
    parameter int ADDR_BITS = 17
)(
    input logic clk,
    input logic rst_n,
    input logic [9:0] vga_x,
    input logic [9:0] vga_y,
    input logic active_video,
    input logic frame_ready,
    input logic [11:0] rd_data,

    output logic [ADDR_BITS-1:0] rd_addr,
    output logic [3:0] vgaRed,
    output logic [3:0] vgaGreen,
    output logic [3:0] vgaBlue
);

logic [8:0] camera_x;
logic [8:0] camera_y;
logic [ADDR_BITS-1:0] camera_x_addr;
logic [ADDR_BITS-1:0] camera_y_addr;
logic active_video_d;
logic frame_ready_d;

assign camera_x = vga_x >> 1;
assign camera_y = vga_y >> 1;

assign camera_x_addr = camera_x;
assign camera_y_addr = camera_y;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rd_addr <= 0;
        active_video_d <= 0;
        frame_ready_d <= 0;
        vgaRed <= 0;
        vgaGreen <= 0;
        vgaBlue <= 0;

    end else begin
        active_video_d <= active_video;
        frame_ready_d <= frame_ready;

        if (active_video) begin
            rd_addr <= (camera_y_addr << 8) + (camera_y_addr << 6) + camera_x_addr; // camera_y * 320 + camera_x
        end else begin
            rd_addr <= 0;
        end

        if (active_video_d && frame_ready_d) begin
            vgaRed <= rd_data[11:8];
            vgaGreen <= rd_data[7:4];
            vgaBlue <= rd_data[3:0];
        
        end else begin
            vgaRed <= 0;
            vgaGreen <= 0;
            vgaBlue <= 0;
        end
    end
end

endmodule
