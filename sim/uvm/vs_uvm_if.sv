`timescale 1ns / 1ps

interface vs_uvm_if(input logic clk_100mhz);

//Camera Input Side
logic cam_pclk;
logic cam_vsync;
logic cam_href;
logic [7:0] cam_data;

//DUT / VGA Side
logic clk_25mhz;
logic rst_n;
logic [15:0] led;
logic [3:0] vgaRed;
logic [3:0] vgaGreen;
logic [3:0] vgaBlue;
logic Hsync;
logic Vsync;

//Write-side probe clock.
//For camera_buffer_test_top this must be cam_pclk.
//For camera_fifo_test_top this must be clk_25mhz.
logic wr_clk;

//Internal DUT Probes
logic active_video;
logic [9:0] x;
logic [9:0] y;
logic wr_en;
logic [16:0] wr_addr;
logic [11:0] wr_data;
logic frame_ready;
logic frame_bad;
logic line_error;
logic fifo_full;
logic fifo_empty;
logic fifo_overflow;
logic fifo_underflow;
logic underflow_event;
logic drop_frame;
logic skip_pixel;
logic capture_enable;

//Scoreboard Helpers
int unsigned input_frame_id;
string dut_name;

clocking cam_cb @(posedge cam_pclk);
    output cam_vsync;
    output cam_href;
    output cam_data;
endclocking

//Write/status sampling must use the DUT write clock, not always VGA clock.
//This is important when camera PCLK is randomized around 25 MHz.
clocking wr_cb @(posedge wr_clk);
    input rst_n;
    input wr_en;
    input wr_addr;
    input wr_data;
    input frame_ready;
    input frame_bad;
    input line_error;
    input fifo_full;
    input fifo_empty;
    input fifo_overflow;
    input fifo_underflow;
    input underflow_event;
    input drop_frame;
    input skip_pixel;
endclocking

//VGA/display sampling always uses the display clock.
clocking mon_cb @(posedge clk_25mhz);
    input rst_n;
    input active_video;
    input x;
    input y;
    input frame_ready;
    input vgaRed;
    input vgaGreen;
    input vgaBlue;
    input Hsync;
    input Vsync;
endclocking

endinterface
