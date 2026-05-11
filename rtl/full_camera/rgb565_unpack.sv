`timescale 1ns / 1ps

module rgb565_unpack (
    input logic clk,
    input logic rst_n,
    input logic [7:0] pixel_byte,
    input logic byte_valid,
    input logic frame_active,
    input logic line_active,

    output logic [15:0] rgb565_pixel,
    output logic pixel_valid
);

logic [7:0] first_byte;
logic pixel_stage;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        first_byte <= 0;
        rgb565_pixel <= 0;
        pixel_valid <= 0;
        pixel_stage <= 0;
        
    end else begin
        pixel_valid <= 0;
        if (byte_valid && frame_active && line_active) begin
            if (pixel_stage == 0) begin
                first_byte <= pixel_byte;
                pixel_stage <= 1;
                
            end else begin
                rgb565_pixel <= {first_byte, pixel_byte};
                pixel_valid <= 1;
                pixel_stage <= 0;
            end
            
        end else begin
            pixel_stage <= 0;
            first_byte <= 0;
            
        end
    end
end

endmodule