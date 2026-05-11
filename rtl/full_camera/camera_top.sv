`timescale 1ns / 1ps

module camera_top(
    input logic clk,
    input logic btnC,
    input logic btnL,
    input logic btnR,
    input logic btnU,
    
    inout logic [7:0] JB,
    inout logic [7:0] JC,
    
    output logic [15:0] led,
    output logic [3:0] vgaRed,
    output logic [3:0] vgaGreen,
    output logic [3:0] vgaBlue,
    output logic Hsync,
    output logic Vsync,
    output logic RsTx
);

//Parameters
localparam int FRAME_WIDTH = 320;
localparam int FRAME_HEIGHT = 240;
localparam int PIXEL_BITS = 12;
localparam int ADDR_BITS = 17;
localparam int FIFO_ADDR_BITS = 14;
localparam int PENDING_ADDR_BITS = 5;

//Clock/Reset
logic clk_25mhz;
logic rst_n;
logic clk_locked;

//Camera Reset Control
logic cam_reset_n;
logic [19:0] cam_reset_count;

//Camera Signals
logic cam_xclk;
logic cam_sioc;
logic cam_pclk;
logic cam_vsync;
logic cam_href;
logic [7:0] cam_data;

//Camera Config Signals
logic config_start;
logic config_busy;
logic config_done;
logic config_error;

logic config_done_latched;
logic config_error_latched;

logic sccb_start;
logic sccb_busy;
logic sccb_done;
logic sccb_error;
logic sccb_ack_fail_addr;
logic sccb_ack_fail_reg;
logic sccb_ack_fail_data;

logic sccb_ack_fail_addr_latched;
logic sccb_ack_fail_reg_latched;
logic sccb_ack_fail_data_latched;

logic [7:0] reg_addr;
logic [7:0] reg_data;

logic [19:0] powerup_count;
logic start_sent;

//VGA Signals
logic active_video;
logic [9:0] x;
logic [9:0] y;

//Capture Signals
logic [7:0] pixel_byte;
logic byte_valid;
logic frame_active;
logic line_active;
logic new_frame;

//Pixel Signals
logic [15:0] rgb565_pixel;
logic pixel_valid;

//Capture Enable Control
logic config_done_cam_meta;
logic config_done_cam;

logic [23:0] settle_count;
logic settle_done;
logic capture_enable;

logic pixel_valid_gated;
logic new_frame_gated;

//Stream Packager Signals
logic packager_drop_frame;
logic packager_fallback_req;
logic packager_skip_pixel;
logic packager_pending_overflow;
logic [PENDING_ADDR_BITS:0] packager_pending_count;

logic fifo_wr_en;
logic fifo_wr_skip;
logic [11:0] fifo_wr_pixel;
logic fifo_wr_sof;
logic fifo_wr_sol;
logic fifo_wr_eol;

//Async FIFO Signals
logic fifo_full;
logic fifo_overflow;
logic fifo_almost_full;
logic fifo_almost_empty;
logic [FIFO_ADDR_BITS:0] fifo_wr_level;
logic [FIFO_ADDR_BITS:0] fifo_rd_level;

logic fifo_rd_en;
logic fifo_rd_skip;
logic [11:0] fifo_rd_pixel;
logic fifo_rd_sof;
logic fifo_rd_sol;
logic fifo_rd_eol;
logic fifo_empty;
logic fifo_underflow;

//FIFO Stream Reader Signals
logic stream_ready;
logic stream_valid;
logic stream_skip;
logic [11:0] stream_pixel;
logic stream_sof;
logic stream_sol;
logic stream_eol;

//Tear Management Signals
logic managed_valid;
logic managed_skip;
logic [11:0] managed_pixel;
logic managed_sof;
logic managed_sol;
logic managed_eol;

logic tear_pause_active;
logic tear_emergency_write;
logic writer_drop_frame;
logic [15:0] tear_pause_count;
logic [9:0] tear_debug_y;

logic underflow_prevent;
logic underflow_event;

//Mode Control Signals
logic btnL_meta;
logic btnL_sync;
logic btnL_sync_d;
logic btnR_meta;
logic btnR_sync;
logic btnR_sync_d;
logic sobel_mode;
logic mode_change_pulse;

//Snapshot Button Signals
logic btnU_meta;
logic btnU_sync;
logic btnU_sync_d;
logic snapshot_start;
logic btnU_armed;

//Sobel Window Signals
logic window_valid;
logic window_has_skip;
logic [11:0] p00;
logic [11:0] p01;
logic [11:0] p02;
logic [11:0] p10;
logic [11:0] p11;
logic [11:0] p12;
logic [11:0] p20;
logic [11:0] p21;
logic [11:0] p22;
logic [9:0] window_x;
logic [9:0] window_y;
logic sobel_window_line_error;

//Sobel Core Signals
logic sobel_valid;
logic [11:0] sobel_pixel;

//Sobel Stream Align Signals
logic sobel_stream_valid;
logic sobel_stream_skip;
logic [11:0] sobel_stream_pixel;
logic sobel_stream_sof;
logic sobel_stream_sol;
logic sobel_stream_eol;
logic sobel_frame_done;
logic sobel_debug_frame_pending;

//Writer Stream Mux Signals
logic writer_stream_ready;
logic writer_stream_valid;
logic writer_stream_skip;
logic [11:0] writer_stream_pixel;
logic writer_stream_sof;
logic writer_stream_sol;
logic writer_stream_eol;
logic writer_frame_error;

//Framebuffer Write Signals
logic wr_en;
logic [ADDR_BITS-1:0] wr_addr;
logic [PIXEL_BITS-1:0] wr_data;
logic frame_ready;
logic frame_done;
logic frame_bad;
logic frame_write_active;
logic line_error;
logic writer_skip_pixel;
logic [9:0] writer_debug_x;
logic [9:0] writer_debug_y;

//Framebuffer Read Signals
logic [ADDR_BITS-1:0] rd_addr;
logic [ADDR_BITS-1:0] vga_rd_addr;
logic [ADDR_BITS-1:0] snapshot_rd_addr;
logic [PIXEL_BITS-1:0] rd_data;
logic fb_wr_en_final;

//Snapshot/UART Signals
logic uart_start;
logic [7:0] uart_data;
logic uart_busy;
logic uart_done;
logic snapshot_busy;
logic snapshot_done;
logic [16:0] snapshot_pixel_count;

//Debug
logic pixel_seen;

//Camera Debug Counters
logic href_d;
logic vsync_d;
logic byte_pair_debug;

logic [15:0] byte_count_line;
logic [15:0] pixel_count_line;
logic [15:0] line_count_frame;

logic [15:0] last_byte_count_line;
logic [15:0] last_pixel_count_line;
logic [15:0] last_line_count_frame;

//Camera Pin Mapping
assign JB[0] = cam_reset_n;     //RST/RESET#, 1 = normal
assign cam_pclk = JB[1];        //PCLK
assign cam_data[3] = JB[2];     //D3
assign JB[3] = 0;               //PWDN, 0 = normal

assign cam_data[0] = JB[4];     //D0
assign cam_data[1] = JB[5];     //D1
assign cam_data[5] = JB[6];     //D5
assign cam_data[2] = JB[7];     //D2

assign cam_vsync = JC[0];       //VSYNC
assign cam_href = JC[1];        //HREF/HS
//JC[2] = SDA/SIOD, connected directly to sccb_master
assign JC[3] = cam_sioc;        //SCL/SIOC

assign cam_data[4] = JC[4];     //D4
assign cam_data[6] = JC[5];     //D6
assign cam_data[7] = JC[6];     //D7
assign JC[7] = cam_xclk;        //MCLK/XCLK

//Clock/Reset
clk_rst u_clk_rst (
    .clk_100mhz(clk),
    .rst_btn(btnC),
    
    .vga_clk(clk_25mhz),
    .xclk(cam_xclk),
    .rst_n(rst_n),
    .clk_locked(clk_locked)
);

//Camera Reset Hold
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        cam_reset_count <= 0;
        cam_reset_n <= 0;
        
    end else begin
        if (cam_reset_count != 20'hFFFFF) begin
            cam_reset_count <= cam_reset_count + 1;
            cam_reset_n <= 0;
            
        end else begin
            cam_reset_n <= 1;
        end
    end
end

//Start Camera Config Once
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        powerup_count <= 0;
        start_sent <= 0;
        config_start <= 0;
        
    end else begin
        config_start <= 0;
        
        if (!cam_reset_n) begin
            powerup_count <= 0;
            start_sent <= 0;
            
        end else if (powerup_count != 20'hFFFFF) begin
            powerup_count <= powerup_count + 1;
            
        end else if (!start_sent) begin
            config_start <= 1;
            start_sent <= 1;
        end
    end
end

//Latch Config Done/Error For LEDs
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        config_done_latched <= 0;
        config_error_latched <= 0;
        sccb_ack_fail_addr_latched <= 0;
        sccb_ack_fail_reg_latched <= 0;
        sccb_ack_fail_data_latched <= 0;
        
    end else begin
        if (config_done) config_done_latched <= 1;
        if (config_error) config_error_latched <= 1;

        if (sccb_done && sccb_error) begin
            if (sccb_ack_fail_addr) sccb_ack_fail_addr_latched <= 1;
            if (sccb_ack_fail_reg)  sccb_ack_fail_reg_latched  <= 1;
            if (sccb_ack_fail_data) sccb_ack_fail_data_latched <= 1;
        end
    end
end

//OV7670 Register Config
ov7670_config u_ov7670_config (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .start(config_start),
    
    .sccb_busy(sccb_busy),
    .sccb_done(sccb_done),
    .sccb_error(sccb_error),
    
    .sccb_start(sccb_start),
    .reg_addr(reg_addr),
    .reg_data(reg_data),
    
    .busy(config_busy),
    .done(config_done),
    .error(config_error)
);

//SCCB Master
sccb_master u_sccb_master (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .start(sccb_start),
    .reg_addr(reg_addr),
    .reg_data(reg_data),

    .busy(sccb_busy),
    .done(sccb_done),
    .error(sccb_error),
    .sioc(cam_sioc),
    .ack_fail_addr(sccb_ack_fail_addr),
    .ack_fail_reg(sccb_ack_fail_reg),
    .ack_fail_data(sccb_ack_fail_data),
    .siod(JC[2])
);

//VGA Timing
vga_timing u_vga_timing (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .hsync(Hsync),
    .vsync(Vsync),
    .active_video(active_video),
    .x(x),
    .y(y)
);

//Camera Capture
ov7670_capture u_ov7670_capture (
    .clk(cam_pclk),
    .rst_n(rst_n),
    .vsync(cam_vsync),
    .href(cam_href),
    .cam_data(cam_data),
    
    .pixel_byte(pixel_byte),
    .byte_valid(byte_valid),
    .frame_active(frame_active),
    .line_active(line_active),
    .new_frame(new_frame)
);

//RGB565 Unpack
rgb565_unpack u_rgb565_unpack (
    .clk(cam_pclk),
    .rst_n(rst_n),
    .pixel_byte(pixel_byte),
    .byte_valid(byte_valid),
    .frame_active(frame_active),
    .line_active(line_active),
    
    .rgb565_pixel(rgb565_pixel),
    .pixel_valid(pixel_valid)
);

//Sync Config Done Into Camera Clock Domain
always_ff @ (posedge cam_pclk or negedge rst_n) begin
    if (!rst_n) begin
        config_done_cam_meta <= 0;
        config_done_cam <= 0;
        
    end else begin
        config_done_cam_meta <= config_done_latched;
        config_done_cam <= config_done_cam_meta;
    end
end

//Camera Capture Start Control
always_ff @ (posedge cam_pclk or negedge rst_n) begin
    if (!rst_n) begin
        settle_count <= 0;
        settle_done <= 0;
        capture_enable <= 0;
        new_frame_gated <= 0;
        
    end else begin
        new_frame_gated <= 0;
        
        if (config_done_cam && !settle_done) begin
            if (settle_count == 24'd7500000) begin
                settle_done <= 1;
            end else begin
                settle_count <= settle_count + 1;
            end
        end
        
        if (settle_done && new_frame) begin
            capture_enable <= 1;
            new_frame_gated <= 1;
        end
    end
end

assign pixel_valid_gated = pixel_valid && capture_enable;

//Mode Control
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        btnL_meta <= 0;
        btnL_sync <= 0;
        btnL_sync_d <= 0;
        btnR_meta <= 0;
        btnR_sync <= 0;
        btnR_sync_d <= 0;
        sobel_mode <= 0;
        mode_change_pulse <= 0;

    end else begin
        btnL_meta <= btnL;
        btnL_sync <= btnL_meta;
        btnL_sync_d <= btnL_sync;

        btnR_meta <= btnR;
        btnR_sync <= btnR_meta;
        btnR_sync_d <= btnR_sync;

        mode_change_pulse <= 0;

        if (btnR_sync && !btnR_sync_d) begin
            if (!sobel_mode) begin
                mode_change_pulse <= 1;
            end

            sobel_mode <= 1;

        end else if (btnL_sync && !btnL_sync_d) begin
            if (sobel_mode) begin
                mode_change_pulse <= 1;
            end

            sobel_mode <= 0;
        end
    end
end

//Snapshot Button Control
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        btnU_meta <= 0;
        btnU_sync <= 0;
        btnU_sync_d <= 0;
        snapshot_start <= 0;
        btnU_armed <= 1;

    end else begin
        btnU_meta <= btnU;
        btnU_sync <= btnU_meta;
        btnU_sync_d <= btnU_sync;

        snapshot_start <= 0;

        if (!btnU_sync) begin
            btnU_armed <= 1;

        end else if (btnU_armed && !snapshot_busy) begin
            snapshot_start <= 1;
            btnU_armed <= 0;
        end
    end
end

//Camera Stream Packager
camera_stream_packager#(
    .H_PIXELS(FRAME_WIDTH),
    .PENDING_ADDR_BITS(PENDING_ADDR_BITS)
) u_camera_stream_packager (
    .clk(cam_pclk),
    .rst_n(rst_n),
    .vsync(cam_vsync),
    .href(cam_href),
    .pixel_valid(pixel_valid_gated),
    .rgb565_pixel(rgb565_pixel),
    .fifo_full(fifo_full),
    .fifo_overflow(fifo_overflow),

    .drop_frame(packager_drop_frame),
    .fallback_req(packager_fallback_req),
    .wr_en(fifo_wr_en),
    .wr_skip(fifo_wr_skip),
    .wr_pixel(fifo_wr_pixel),
    .wr_sof(fifo_wr_sof),
    .wr_sol(fifo_wr_sol),
    .wr_eol(fifo_wr_eol),
    .skip_pixel(packager_skip_pixel),
    .pending_overflow(packager_pending_overflow),
    .pending_count_debug(packager_pending_count)
);

//Async Stream FIFO
async_fifo #(
    .FIFO_ADDR_BITS(FIFO_ADDR_BITS)
) u_async_stream_fifo (
    .wr_clk(cam_pclk),
    .wr_rst_n(rst_n),
    .wr_en(fifo_wr_en),
    .wr_skip(fifo_wr_skip),
    .wr_pixel(fifo_wr_pixel),
    .wr_sof(fifo_wr_sof),
    .wr_sol(fifo_wr_sol),
    .wr_eol(fifo_wr_eol),

    .full(fifo_full),
    .overflow(fifo_overflow),
    .almost_full(fifo_almost_full),
    .wr_level(fifo_wr_level),

    .rd_clk(clk_25mhz),
    .rd_rst_n(rst_n),
    .rd_en(fifo_rd_en),

    .rd_skip(fifo_rd_skip),
    .rd_pixel(fifo_rd_pixel),
    .rd_sof(fifo_rd_sof),
    .rd_sol(fifo_rd_sol),
    .rd_eol(fifo_rd_eol),
    .empty(fifo_empty),
    .underflow(fifo_underflow),
    .almost_empty(fifo_almost_empty),
    .rd_level(fifo_rd_level)
);

//FIFO Stream Reader
fifo_stream_reader u_fifo_stream_reader (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .fifo_empty(fifo_empty),
    .fifo_underflow(fifo_underflow),
    .fifo_skip(fifo_rd_skip),
    .fifo_pixel(fifo_rd_pixel),
    .fifo_sof(fifo_rd_sof),
    .fifo_sol(fifo_rd_sol),
    .fifo_eol(fifo_rd_eol),
    .stream_ready(stream_ready),

    .rd_en(fifo_rd_en),
    .stream_valid(stream_valid),
    .stream_skip(stream_skip),
    .stream_pixel(stream_pixel),
    .stream_sof(stream_sof),
    .stream_sol(stream_sol),
    .stream_eol(stream_eol),
    .underflow_prevent(underflow_prevent),
    .underflow_event(underflow_event)
);

//Tear Management / Hazard Handling
tear_management #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .FIFO_ADDR_BITS(FIFO_ADDR_BITS),
    .VGA_ACTIVE_V(480),
    .VGA_TOTAL_V(525),
    .LOW_WATERMARK(4096),
    .START_WATERMARK(12288),
    .HIGH_WATERMARK(20480),
    .FORCE_RELEASE_WATERMARK(28672),
    .CRITICAL_WATERMARK(31744),
    .MAX_PAUSE_CYCLES(24000),
    .SAFE_MARGIN_LINES(14),
    .MID_SAFE_MARGIN_LINES(10),
    .MIN_SAFE_MARGIN_LINES(6),
    .FORCE_SAFE_MARGIN_LINES(4),
    .START_ACTIVE_Y(400),
    .START_BLANK_LAST_Y(524)
) u_tear_management (
    .clk(clk_25mhz),
    .rst_n(rst_n),

    .stream_valid(stream_valid),
    .stream_skip(stream_skip),
    .stream_pixel(stream_pixel),
    .stream_sof(stream_sof),
    .stream_sol(stream_sol),
    .stream_eol(stream_eol),

    .stream_ready(stream_ready),

    .managed_valid(managed_valid),
    .managed_skip(managed_skip),
    .managed_pixel(managed_pixel),
    .managed_sof(managed_sof),
    .managed_sol(managed_sol),
    .managed_eol(managed_eol),

    .managed_ready(1'b1),

    .vga_y(y),
    .active_video(active_video),

    .fifo_level(fifo_rd_level),
    .fifo_almost_full(fifo_almost_full),
    .fifo_overflow(fifo_overflow),

    .pause_active(tear_pause_active),
    .emergency_write(tear_emergency_write),
    .drop_frame(writer_drop_frame),
    .pause_count_debug(tear_pause_count),
    .managed_debug_y(tear_debug_y)
);

//Sobel Window 3x3
sobel_window_3x3 #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT)
) u_sobel_window_3x3 (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .stream_valid(managed_valid),
    .stream_skip(managed_skip),
    .stream_pixel(managed_pixel),
    .stream_sof(managed_sof),
    .stream_sol(managed_sol),
    .stream_eol(managed_eol),

    .window_valid(window_valid),
    .window_has_skip(window_has_skip),
    .p00(p00),
    .p01(p01),
    .p02(p02),
    .p10(p10),
    .p11(p11),
    .p12(p12),
    .p20(p20),
    .p21(p21),
    .p22(p22),
    .window_x(window_x),
    .window_y(window_y),
    .line_error(sobel_window_line_error)
);

//Sobel Core
sobel_core u_sobel_core (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .window_valid(window_valid),
    .window_has_skip(window_has_skip),

    .p00(p00),
    .p01(p01),
    .p02(p02),
    .p10(p10),
    .p11(p11),
    .p12(p12),
    .p20(p20),
    .p21(p21),
    .p22(p22),

    .sobel_valid(sobel_valid),
    .sobel_pixel(sobel_pixel)
);

//Sobel Stream Align
sobel_stream_align #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT)
) u_sobel_stream_align (
    .clk(clk_25mhz),
    .rst_n(rst_n),

    .stream_valid(managed_valid),
    .stream_sof(managed_sof),

    .sobel_valid(sobel_valid),
    .sobel_pixel(sobel_pixel),

    .sobel_stream_valid(sobel_stream_valid),
    .sobel_stream_skip(sobel_stream_skip),
    .sobel_stream_pixel(sobel_stream_pixel),
    .sobel_stream_sof(sobel_stream_sof),
    .sobel_stream_sol(sobel_stream_sol),
    .sobel_stream_eol(sobel_stream_eol),

    .frame_done(sobel_frame_done),
    .debug_frame_pending(sobel_debug_frame_pending)
);

//Writer Stream Mux
assign writer_stream_valid = sobel_mode ? sobel_stream_valid : managed_valid;
assign writer_stream_skip = sobel_mode ? sobel_stream_skip : managed_skip;
assign writer_stream_pixel = sobel_mode ? sobel_stream_pixel : managed_pixel;
assign writer_stream_sof = sobel_mode ? sobel_stream_sof : managed_sof;
assign writer_stream_sol = sobel_mode ? sobel_stream_sol : managed_sol;
assign writer_stream_eol = sobel_mode ? sobel_stream_eol : managed_eol;

assign writer_frame_error = underflow_event || mode_change_pulse || (sobel_mode && sobel_window_line_error);

//Stream Framebuffer Writer
stream_framebuffer_writer #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .ADDR_BITS(ADDR_BITS)
) u_stream_framebuffer_writer (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .stream_valid(writer_stream_valid),
    .stream_skip(writer_stream_skip),
    .stream_pixel(writer_stream_pixel),
    .stream_sof(writer_stream_sof),
    .stream_sol(writer_stream_sol),
    .stream_eol(writer_stream_eol),
    .frame_error(writer_frame_error),

    .stream_ready(writer_stream_ready),
    .wr_en(wr_en),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    .frame_ready(frame_ready),
    .frame_done(frame_done),
    .frame_bad(frame_bad),
    .frame_write_active(frame_write_active),
    .line_error(line_error),
    .skip_pixel(writer_skip_pixel),
    .debug_x(writer_debug_x),
    .debug_y(writer_debug_y)
);

assign fb_wr_en_final = snapshot_busy ? 1'b0 : wr_en;
assign rd_addr = snapshot_busy ? snapshot_rd_addr : vga_rd_addr;

//Framebuffer Memory
framebuffer_stream #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .ADDR_BITS(ADDR_BITS)
) u_framebuffer_stream (
    .wr_clk(clk_25mhz),
    .wr_en(fb_wr_en_final),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    
    .rd_clk(clk_25mhz),
    .rd_addr(rd_addr),
    .rd_data(rd_data)
);

//Framebuffer Reader
framebuffer_reader #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .ADDR_BITS(ADDR_BITS)
) u_framebuffer_reader (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .vga_x(x),
    .vga_y(y),
    .active_video(active_video),
    .frame_ready(frame_ready),
    .rd_data(rd_data),

    .rd_addr(vga_rd_addr),
    .vgaRed(vgaRed),
    .vgaGreen(vgaGreen),
    .vgaBlue(vgaBlue)
);

//Snapshot Capture
snapshot_capture #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT)
) u_snapshot_capture (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .start(snapshot_start),
    .frame_ready(frame_ready),

    .fb_rd_addr(snapshot_rd_addr),
    .fb_rd_data(rd_data),

    .uart_busy(uart_busy),
    .uart_done(uart_done),
    .uart_start(uart_start),
    .uart_data(uart_data),

    .busy(snapshot_busy),
    .done(snapshot_done),
    .pixel_count(snapshot_pixel_count)
);

//UART TX
uart_tx #(
    .CLK_FREQ(25000000),
    .BAUD_RATE(115200)
) u_uart_tx (
    .clk(clk_25mhz),
    .rst_n(rst_n),
    .tx_start(uart_start),
    .tx_data(uart_data),

    .tx(RsTx),
    .busy(uart_busy),
    .done(uart_done)
);

//Pixel Seen Latch
always_ff @ (posedge cam_pclk or negedge rst_n) begin
    if (!rst_n) begin
        pixel_seen <= 0;
        
    end else begin
        if (pixel_valid) pixel_seen <= 1;
    end
end

//Camera Debug Counters
always_ff @ (posedge cam_pclk or negedge rst_n) begin
    if (!rst_n) begin
        href_d <= 0;
        vsync_d <= 0;
        byte_pair_debug <= 0;
        
        byte_count_line <= 0;
        pixel_count_line <= 0;
        line_count_frame <= 0;
        
        last_byte_count_line <= 0;
        last_pixel_count_line <= 0;
        last_line_count_frame <= 0;
        
    end else begin
        href_d <= cam_href;
        vsync_d <= cam_vsync;
        
        if (cam_href) begin
            byte_count_line <= byte_count_line + 1;
            
            if (byte_pair_debug) begin
                pixel_count_line <= pixel_count_line + 1;
                byte_pair_debug <= 0;
                
            end else begin
                byte_pair_debug <= 1;
            end
        end
        
        if (href_d && !cam_href) begin
            last_byte_count_line <= byte_count_line;
            last_pixel_count_line <= pixel_count_line;
            
            byte_count_line <= 0;
            pixel_count_line <= 0;
            byte_pair_debug <= 0;
            line_count_frame <= line_count_frame + 1;
        end
        
        if (vsync_d && !cam_vsync) begin
            last_line_count_frame <= line_count_frame;
            line_count_frame <= 0;
        end
    end
end

//Debug LEDs
assign led[0] = clk_locked;
assign led[1] = config_done_latched;
assign led[2] = frame_ready;
assign led[3] = pixel_seen;
assign led[4] = config_busy;
assign led[5] = config_error_latched;
assign led[6] = settle_done;
assign led[7] = capture_enable;

// If config_error is ON, LEDs 8/9/10 show SCCB ACK fail.
// If config_error is OFF, LEDs 8/9/10 show FIFO status.
assign led[8]  = config_error_latched ? sccb_ack_fail_addr_latched : fifo_full;
assign led[9]  = config_error_latched ? sccb_ack_fail_reg_latched  : fifo_overflow;
assign led[10] = config_error_latched ? sccb_ack_fail_data_latched : fifo_empty;

assign led[11] = underflow_prevent;
assign led[12] = stream_valid;
assign led[13] = tear_pause_active || tear_emergency_write;
assign led[14] = frame_bad || line_error || sobel_window_line_error || writer_drop_frame;
assign led[15] = snapshot_busy;

endmodule
