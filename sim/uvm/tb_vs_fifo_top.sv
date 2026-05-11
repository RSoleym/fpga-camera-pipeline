`timescale 1ns / 1ps

module tb_vs_fifo_top;

import uvm_pkg::*;
import vs_uvm_pkg::*;

logic clk;
logic btnC;
tri [7:0] JB;
tri [7:0] JC;

logic [15:0] led;
logic [3:0] vgaRed;
logic [3:0] vgaGreen;
logic [3:0] vgaBlue;
logic Hsync;
logic Vsync;

vs_uvm_if vif(clk);

camera_fifo_test_top dut (
    .clk(clk),
    .btnC(btnC),
    .JB(JB),
    .JC(JC),
    .led(led),
    .vgaRed(vgaRed),
    .vgaGreen(vgaGreen),
    .vgaBlue(vgaBlue),
    .Hsync(Hsync),
    .Vsync(Vsync)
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

assign JB[1] = vif.cam_pclk;
assign JB[2] = vif.cam_data[3];
assign JB[4] = vif.cam_data[0];
assign JB[5] = vif.cam_data[1];
assign JB[6] = vif.cam_data[5];
assign JB[7] = vif.cam_data[2];

assign JC[0] = vif.cam_vsync;
assign JC[1] = vif.cam_href;
assign JC[4] = vif.cam_data[4];
assign JC[5] = vif.cam_data[6];
assign JC[6] = vif.cam_data[7];

pullup(JC[2]);

assign vif.clk_25mhz = dut.clk_25mhz;
assign vif.wr_clk = dut.clk_25mhz;
assign vif.rst_n = dut.rst_n;
assign vif.led = led;
assign vif.vgaRed = vgaRed;
assign vif.vgaGreen = vgaGreen;
assign vif.vgaBlue = vgaBlue;
assign vif.Hsync = Hsync;
assign vif.Vsync = Vsync;
assign vif.active_video = dut.active_video;
assign vif.x = dut.x;
assign vif.y = dut.y;
assign vif.wr_en = dut.wr_en;
assign vif.wr_addr = dut.wr_addr;
assign vif.wr_data = dut.wr_data;
assign vif.frame_ready = dut.frame_ready;
assign vif.frame_bad = dut.frame_bad;
assign vif.line_error = dut.line_error;
assign vif.fifo_full = dut.fifo_full;
assign vif.fifo_empty = dut.fifo_empty;
assign vif.fifo_overflow = dut.fifo_overflow;
assign vif.fifo_underflow = dut.fifo_underflow;
assign vif.underflow_event = dut.underflow_event;
assign vif.drop_frame = (dut.packager_drop_frame || dut.writer_drop_frame);
assign vif.skip_pixel = dut.writer_skip_pixel;
assign vif.capture_enable = dut.capture_enable;

initial begin
    wait (dut.rst_n === 1'b1);
    repeat (10) @(posedge clk);

    force dut.cam_reset_n = 1'b1;
    force dut.config_done_latched = 1'b1;
    force dut.config_error_latched = 1'b0;
    force dut.settle_done = 1'b1;
    force dut.capture_enable = 1'b1;
end

vs_dut_assertions u_vs_dut_assertions (
    .clk(vif.clk_25mhz),
    .rst_n(vif.rst_n),
    .active_video(vif.active_video),
    .x(vif.x),
    .y(vif.y),
    .wr_en(vif.wr_en),
    .wr_addr(vif.wr_addr),
    .frame_ready(vif.frame_ready),
    .vgaRed(vif.vgaRed),
    .vgaGreen(vif.vgaGreen),
    .vgaBlue(vif.vgaBlue),
    .Hsync(vif.Hsync),
    .Vsync(vif.Vsync)
);

initial begin
    vif.dut_name = "fifo";

    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.cam_agent.driver", "driver_vif", vif);
    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.buffer_monitor", "mon_vif", vif);
    uvm_config_db #(bit)::set(null, "uvm_test_top", "compare_mode", 0);
    uvm_config_db #(string)::set(null, "uvm_test_top", "dut_name", "camera_fifo_test_top");

    if (!$test$plusargs("UVM_TESTNAME")) begin
        run_test("vs_smoke_test");
    end else begin
        run_test();
    end
end

endmodule
