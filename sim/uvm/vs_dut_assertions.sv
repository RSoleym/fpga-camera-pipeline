`timescale 1ns / 1ps

module vs_dut_assertions #(
    parameter int ADDR_BITS = 17,
    parameter int FRAME_PIXELS = 320 * 240,
    parameter int STARTUP_WAIT = 200
)(
    input logic clk,
    input logic rst_n,

    input logic active_video,
    input logic [9:0] x,
    input logic [9:0] y,

    input logic wr_en,
    input logic [ADDR_BITS-1:0] wr_addr,

    input logic frame_ready,

    input logic [3:0] vgaRed,
    input logic [3:0] vgaGreen,
    input logic [3:0] vgaBlue,
    input logic Hsync,
    input logic Vsync
);

logic [15:0] startup_count;
logic startup_done;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        startup_count <= 0;
        startup_done <= 0;
    end else begin
        if (startup_count < STARTUP_WAIT) begin
            startup_count <= startup_count + 1;
            startup_done <= 0;
        end else begin
            startup_done <= 1;
        end
    end
end

// Only check VGA sync, not RGB.
// RGB can be X in simulation if framebuffer memory is not fully initialized.
property p_no_unknown_sync;
    @(posedge clk) disable iff (!rst_n || !startup_done)
    !$isunknown({Hsync, Vsync});
endproperty

// Only check x/y when active_video is cleanly high.
property p_active_xy_range;
    @(posedge clk) disable iff (!rst_n || !startup_done)
    (active_video === 1'b1) |->
    (!$isunknown({x, y}) && (x < 10'd640) && (y < 10'd480));
endproperty

// Only check framebuffer write address when wr_en is cleanly high.
property p_write_addr_range;
    @(posedge clk) disable iff (!rst_n || !startup_done)
    (wr_en === 1'b1) |->
    (!$isunknown(wr_addr) && (wr_addr < FRAME_PIXELS));
endproperty

// frame_ready should not be X after startup.
property p_frame_ready_not_x_after_startup;
    @(posedge clk) disable iff (!rst_n || !startup_done)
    !$isunknown(frame_ready);
endproperty

assert property (p_no_unknown_sync)
    else $error("VS_ASSERT: VGA sync contains X/Z");

assert property (p_active_xy_range)
    else $error("VS_ASSERT: active_video asserted with invalid x/y");

assert property (p_write_addr_range)
    else $error("VS_ASSERT: framebuffer write address out of range or X");

assert property (p_frame_ready_not_x_after_startup)
    else $error("VS_ASSERT: frame_ready contains X/Z after startup");

endmodule