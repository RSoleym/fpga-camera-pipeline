`timescale 1ns / 1ps

module framebuffer_stream #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240,
    parameter int ADDR_BITS = 17

)(
    input logic wr_clk,
    input logic wr_en,
    input logic [ADDR_BITS - 1:0] wr_addr,
    input logic [11:0] wr_data,
    
    input logic rd_clk,
    input logic [ADDR_BITS - 1:0] rd_addr,
    
    output logic [11:0] rd_data
);

localparam int FRAME_PIXELS = FRAME_WIDTH * FRAME_HEIGHT;

(* ram_style = "block" *) logic [11:0] frame_data [FRAME_PIXELS - 1:0]; 

always_ff @ (posedge wr_clk) begin
    if (wr_en && wr_addr < FRAME_PIXELS) frame_data [wr_addr] <= wr_data;
 
end

always_ff @ (posedge rd_clk) begin
    if (rd_addr < FRAME_PIXELS) rd_data <= frame_data [rd_addr];
    else rd_data <= 0;
 
end

endmodule
