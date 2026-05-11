`timescale 1ns / 1ps

module tb_vs_compare_top;

import uvm_pkg::*;
import vs_uvm_pkg::*;

logic clk;
logic btnC;

tri [7:0] JB_buffer;
tri [7:0] JC_buffer;
tri [7:0] JB_fifo;
tri [7:0] JC_fifo;

logic [15:0] led_buffer;
logic [3:0] vgaRed_buffer;
logic [3:0] vgaGreen_buffer;
logic [3:0] vgaBlue_buffer;
logic Hsync_buffer;
logic Vsync_buffer;

logic [15:0] led_fifo;
logic [3:0] vgaRed_fifo;
logic [3:0] vgaGreen_fifo;
logic [3:0] vgaBlue_fifo;
logic Hsync_fifo;
logic Vsync_fifo;

vs_uvm_if buffer_vif(clk);
vs_uvm_if fifo_vif(clk);

camera_buffer_test_top dut_buffer (
    .clk(clk),
    .btnC(btnC),
    .JB(JB_buffer),
    .JC(JC_buffer),
    .led(led_buffer),
    .vgaRed(vgaRed_buffer),
    .vgaGreen(vgaGreen_buffer),
    .vgaBlue(vgaBlue_buffer),
    .Hsync(Hsync_buffer),
    .Vsync(Vsync_buffer)
);

camera_fifo_test_top dut_fifo (
    .clk(clk),
    .btnC(btnC),
    .JB(JB_fifo),
    .JC(JC_fifo),
    .led(led_fifo),
    .vgaRed(vgaRed_fifo),
    .vgaGreen(vgaGreen_fifo),
    .vgaBlue(vgaBlue_fifo),
    .Hsync(Hsync_fifo),
    .Vsync(Vsync_fifo)
);

initial begin
    clk = 0;
    forever #5 clk = ~clk;
end

initial begin
    btnC = 1;
    repeat (20) @(posedge clk);
    btnC = 0;
end

//Same UVM camera stimulus feeds both DUTs.
assign JB_buffer[1] = buffer_vif.cam_pclk;
assign JB_buffer[2] = buffer_vif.cam_data[3];
assign JB_buffer[4] = buffer_vif.cam_data[0];
assign JB_buffer[5] = buffer_vif.cam_data[1];
assign JB_buffer[6] = buffer_vif.cam_data[5];
assign JB_buffer[7] = buffer_vif.cam_data[2];

assign JC_buffer[0] = buffer_vif.cam_vsync;
assign JC_buffer[1] = buffer_vif.cam_href;
assign JC_buffer[4] = buffer_vif.cam_data[4];
assign JC_buffer[5] = buffer_vif.cam_data[6];
assign JC_buffer[6] = buffer_vif.cam_data[7];

assign JB_fifo[1] = buffer_vif.cam_pclk;
assign JB_fifo[2] = buffer_vif.cam_data[3];
assign JB_fifo[4] = buffer_vif.cam_data[0];
assign JB_fifo[5] = buffer_vif.cam_data[1];
assign JB_fifo[6] = buffer_vif.cam_data[5];
assign JB_fifo[7] = buffer_vif.cam_data[2];

assign JC_fifo[0] = buffer_vif.cam_vsync;
assign JC_fifo[1] = buffer_vif.cam_href;
assign JC_fifo[4] = buffer_vif.cam_data[4];
assign JC_fifo[5] = buffer_vif.cam_data[6];
assign JC_fifo[6] = buffer_vif.cam_data[7];

pullup(JC_buffer[2]);
pullup(JC_fifo[2]);

//Buffer DUT probes
assign buffer_vif.clk_25mhz = dut_buffer.clk_25mhz;
assign buffer_vif.wr_clk = dut_buffer.cam_pclk;
assign buffer_vif.rst_n = dut_buffer.rst_n;
assign buffer_vif.led = led_buffer;
assign buffer_vif.vgaRed = vgaRed_buffer;
assign buffer_vif.vgaGreen = vgaGreen_buffer;
assign buffer_vif.vgaBlue = vgaBlue_buffer;
assign buffer_vif.Hsync = Hsync_buffer;
assign buffer_vif.Vsync = Vsync_buffer;
assign buffer_vif.active_video = dut_buffer.active_video;
assign buffer_vif.x = dut_buffer.x;
assign buffer_vif.y = dut_buffer.y;
assign buffer_vif.wr_en = dut_buffer.wr_en;
assign buffer_vif.wr_addr = dut_buffer.wr_addr;
assign buffer_vif.wr_data = dut_buffer.wr_data;
assign buffer_vif.frame_ready = dut_buffer.frame_ready;
assign buffer_vif.frame_bad = 1'b0;
assign buffer_vif.line_error = 1'b0;
assign buffer_vif.fifo_full = 1'b0;
assign buffer_vif.fifo_empty = 1'b0;
assign buffer_vif.fifo_overflow = 1'b0;
assign buffer_vif.fifo_underflow = 1'b0;
assign buffer_vif.underflow_event = 1'b0;
assign buffer_vif.drop_frame = 1'b0;
assign buffer_vif.skip_pixel = 1'b0;
assign buffer_vif.capture_enable = dut_buffer.capture_enable;

//FIFO DUT probes
assign fifo_vif.clk_25mhz = dut_fifo.clk_25mhz;
assign fifo_vif.wr_clk = dut_fifo.clk_25mhz;
assign fifo_vif.rst_n = dut_fifo.rst_n;
assign fifo_vif.led = led_fifo;
assign fifo_vif.vgaRed = vgaRed_fifo;
assign fifo_vif.vgaGreen = vgaGreen_fifo;
assign fifo_vif.vgaBlue = vgaBlue_fifo;
assign fifo_vif.Hsync = Hsync_fifo;
assign fifo_vif.Vsync = Vsync_fifo;
assign fifo_vif.active_video = dut_fifo.active_video;
assign fifo_vif.x = dut_fifo.x;
assign fifo_vif.y = dut_fifo.y;
assign fifo_vif.wr_en = dut_fifo.wr_en;
assign fifo_vif.wr_addr = dut_fifo.wr_addr;
assign fifo_vif.wr_data = dut_fifo.wr_data;
assign fifo_vif.frame_ready = dut_fifo.frame_ready;
assign fifo_vif.frame_bad = dut_fifo.frame_bad;
assign fifo_vif.line_error = dut_fifo.line_error;
assign fifo_vif.fifo_full = dut_fifo.fifo_full;
assign fifo_vif.fifo_empty = dut_fifo.fifo_empty;
assign fifo_vif.fifo_overflow = dut_fifo.fifo_overflow;
assign fifo_vif.fifo_underflow = dut_fifo.fifo_underflow;
assign fifo_vif.underflow_event = dut_fifo.underflow_event;
assign fifo_vif.drop_frame = (dut_fifo.packager_drop_frame || dut_fifo.writer_drop_frame);
assign fifo_vif.skip_pixel = dut_fifo.writer_skip_pixel;
assign fifo_vif.capture_enable = dut_fifo.capture_enable;
assign fifo_vif.input_frame_id = buffer_vif.input_frame_id;

initial begin
    wait (dut_buffer.rst_n === 1'b1 && dut_fifo.rst_n === 1'b1);
    repeat (10) @(posedge clk);

    force dut_buffer.cam_reset_n = 1'b1;
    force dut_buffer.config_done_latched = 1'b1;
    force dut_buffer.config_error_latched = 1'b0;
    force dut_buffer.settle_done = 1'b1;
    force dut_buffer.capture_enable = 1'b1;

    force dut_fifo.cam_reset_n = 1'b1;
    force dut_fifo.config_done_latched = 1'b1;
    force dut_fifo.config_error_latched = 1'b0;
    force dut_fifo.settle_done = 1'b1;
    force dut_fifo.capture_enable = 1'b1;
end

vs_dut_assertions u_buffer_assertions (
    .clk(buffer_vif.clk_25mhz),
    .rst_n(buffer_vif.rst_n),
    .active_video(buffer_vif.active_video),
    .x(buffer_vif.x),
    .y(buffer_vif.y),
    .wr_en(buffer_vif.wr_en),
    .wr_addr(buffer_vif.wr_addr),
    .frame_ready(buffer_vif.frame_ready),
    .vgaRed(buffer_vif.vgaRed),
    .vgaGreen(buffer_vif.vgaGreen),
    .vgaBlue(buffer_vif.vgaBlue),
    .Hsync(buffer_vif.Hsync),
    .Vsync(buffer_vif.Vsync)
);

vs_dut_assertions u_fifo_assertions (
    .clk(fifo_vif.clk_25mhz),
    .rst_n(fifo_vif.rst_n),
    .active_video(fifo_vif.active_video),
    .x(fifo_vif.x),
    .y(fifo_vif.y),
    .wr_en(fifo_vif.wr_en),
    .wr_addr(fifo_vif.wr_addr),
    .frame_ready(fifo_vif.frame_ready),
    .vgaRed(fifo_vif.vgaRed),
    .vgaGreen(fifo_vif.vgaGreen),
    .vgaBlue(fifo_vif.vgaBlue),
    .Hsync(fifo_vif.Hsync),
    .Vsync(fifo_vif.Vsync)
);

initial begin
    buffer_vif.dut_name = "buffer";
    fifo_vif.dut_name = "fifo";

    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.cam_agent.driver", "driver_vif", buffer_vif);
    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.buffer_monitor", "mon_vif", buffer_vif);
    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.fifo_monitor", "mon_vif", fifo_vif);
    uvm_config_db #(bit)::set(null, "uvm_test_top", "compare_mode", 1);
    uvm_config_db #(string)::set(null, "uvm_test_top", "dut_name", "vs_compare");

    if (!$test$plusargs("UVM_TESTNAME")) begin
        run_test("vs_compare_test");
    end else begin
        run_test();
    end
end

endmodule
