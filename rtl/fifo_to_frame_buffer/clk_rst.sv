`timescale 1ns / 1ps

module clk_rst(
    input logic clk_100mhz,
    input logic rst_btn,

    output logic vga_clk,
    output logic xclk,
    output logic rst_n,
    output logic clk_locked
);

logic clk_25mhz;
logic clk_50mhz;
logic locked;

clk_wiz_0 u_clk_wiz_0 (
    .clk_in1 (clk_100mhz),
    .reset (rst_btn),
    .clk_out1 (clk_25mhz),
    .clk_out2 (clk_50mhz),
    .locked (locked)
);

assign vga_clk = clk_25mhz;
assign xclk = clk_25mhz;

assign clk_locked = locked;
assign rst_n = ~rst_btn && locked;

endmodule
