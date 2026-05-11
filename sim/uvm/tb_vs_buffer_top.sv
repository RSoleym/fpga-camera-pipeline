`timescale 1ns / 1ps

module tb_vs_buffer_top;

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

camera_buffer_test_top dut (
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

//100 MHz board clock
initial begin
    clk = 0;
    forever #5 clk = ~clk;
end

//Reset button is active-high in clk_rst.
initial begin
    btnC = 1;
    repeat (20) @(posedge clk);
    btnC = 0;
end

//Drive OV7670 input pins from UVM interface.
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

//Keep SIOD from floating. VS UVM bypasses SCCB config, so this is just line stability.
pullup(JC[2]);

//Connect DUT outputs/probes into the UVM interface.
assign vif.clk_25mhz = dut.clk_25mhz;
assign vif.wr_clk = dut.cam_pclk;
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
assign vif.frame_bad = 1'b0;
assign vif.line_error = 1'b0;
assign vif.fifo_full = 1'b0;
assign vif.fifo_empty = 1'b0;
assign vif.fifo_overflow = 1'b0;
assign vif.fifo_underflow = 1'b0;
assign vif.underflow_event = 1'b0;
assign vif.drop_frame = 1'b0;
assign vif.skip_pixel = 1'b0;
assign vif.capture_enable = dut.capture_enable;

//VS UVM tests the imaging dataflow, not SCCB config timing.
//So config/settle are bypassed here to keep simulation focused and fast.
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
    vif.dut_name = "buffer";

    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.cam_agent.driver", "driver_vif", vif);
    uvm_config_db #(virtual vs_uvm_if)::set(null, "uvm_test_top.env.buffer_monitor", "mon_vif", vif);
    uvm_config_db #(bit)::set(null, "uvm_test_top", "compare_mode", 0);
    uvm_config_db #(string)::set(null, "uvm_test_top", "dut_name", "camera_buffer_test_top");

    if (!$test$plusargs("UVM_TESTNAME")) begin
        run_test("vs_smoke_test");
    end else begin
        run_test();
    end
end

endmodule
