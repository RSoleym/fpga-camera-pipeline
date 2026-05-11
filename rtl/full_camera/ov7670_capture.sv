`timescale 1ns / 1ps

module ov7670_capture(
    input logic clk,
    input logic rst_n,  
    input logic vsync,
    input logic href,
    input logic [7:0] cam_data,
    
    output logic [7:0] pixel_byte,
    output logic byte_valid,
    output logic frame_active,
    output logic line_active,
    output logic new_frame
);

logic vsync_d;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        pixel_byte <= 0;
        byte_valid <= 0;
        frame_active <= 0;
        line_active <= 0;
        new_frame <= 0;
        vsync_d <= 0;
        
    end else begin
        vsync_d <= vsync;
        
        frame_active <= !vsync;
        line_active <= href && !vsync;
        byte_valid <= 0;
        new_frame <= 0;
        
        if (vsync_d && !vsync) new_frame <= 1;
        
        if (!vsync && href) begin
            pixel_byte <= cam_data;
            byte_valid <= 1;
        end
    end
end

endmodule