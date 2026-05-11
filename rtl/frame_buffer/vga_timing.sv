`timescale 1ns / 1ps

module vga_timing(
    input logic clk,
    input logic rst_n,
    
    output logic hsync,
    output logic vsync,
    output logic active_video,
    output logic [9:0] x,
    output logic [9:0] y 
);

//active pixel
localparam int hori_px = 640; 
localparam int vert_px = 480; 

//front porch
localparam int hori_fp = 16; 
localparam int vert_fp = 10; 

//signal pulse
localparam int hori_sp = 96;
localparam int vert_sp = 2;

//back porch
localparam int hori_bp = 48; 
localparam int vert_bp = 33;

//total timing
localparam int hori_tot = hori_px + hori_fp + hori_sp + hori_bp; 
localparam int vert_tot = vert_px + vert_fp + vert_sp + vert_bp;

//sync timing
localparam int hori_sync_start = hori_px + hori_fp; 
localparam int hori_sync_end = hori_px + hori_fp + hori_sp; 

localparam int vert_sync_start = vert_px + vert_fp; 
localparam int vert_sync_end = vert_px + vert_fp + vert_sp; 

assign active_video = (x < hori_px) && (y < vert_px);

assign hsync = ~((x >= hori_sync_start) && (x < hori_sync_end));
assign vsync = ~((y >= vert_sync_start) && (y < vert_sync_end));

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        x <= 0;
        y <= 0;
        
    end else begin
        if (x < (hori_tot - 1)) x <= x + 1;
        else begin 
            x <= 0;
            if (y < (vert_tot - 1)) y <= y + 1;
            else y <= 0;
        end
    end
end


endmodule