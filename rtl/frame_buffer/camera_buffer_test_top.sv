`timescale 1ns / 1ps

module camera_buffer_test_top(
    input logic clk,
    input logic btnC,
    
    inout logic [7:0] JB,
    inout logic [7:0] JC,
    
    output logic [15:0] led,
    output logic [3:0] vgaRed,
    output logic [3:0] vgaGreen,
    output logic [3:0] vgaBlue,
    output logic Hsync,
    output logic Vsync
);

//Parameters
localparam int FRAME_WIDTH = 320;
localparam int FRAME_HEIGHT = 240;
localparam int PIXEL_BITS = 12;
localparam int ADDR_BITS = 17;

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
logic line_active_gated;
logic new_frame_gated;

//Framebuffer Signals
logic wr_en;
logic [ADDR_BITS-1:0] wr_addr;
logic [PIXEL_BITS-1:0] wr_data;
logic frame_ready;

logic [ADDR_BITS-1:0] rd_addr;
logic [PIXEL_BITS-1:0] rd_data;

//CDC
logic frame_ready_meta;
logic frame_ready_vga;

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

        // Capture which ACK phase failed. These are valid when sccb_done pulses.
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
assign line_active_gated = line_active && capture_enable;

//Framebuffer Writer
framebuffer_writer #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .ADDR_BITS(ADDR_BITS)
) u_framebuffer_writer (
    .clk(cam_pclk),
    .rst_n(rst_n),
    .new_frame(new_frame_gated),
    .line_active(line_active_gated),
    .pixel_valid(pixel_valid_gated),
    .rgb565_pixel(rgb565_pixel),

    .wr_en(wr_en),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    .frame_ready(frame_ready)
);

//Sync frame_ready Into VGA Clock Domain
always_ff @ (posedge clk_25mhz or negedge rst_n) begin
    if (!rst_n) begin
        frame_ready_meta <= 0;
        frame_ready_vga <= 0;
        
    end else begin
        frame_ready_meta <= frame_ready;
        frame_ready_vga <= frame_ready_meta;
    end
end

//Framebuffer Memory
framebuffer_stream #(
    .FRAME_WIDTH(FRAME_WIDTH),
    .FRAME_HEIGHT(FRAME_HEIGHT),
    .ADDR_BITS(ADDR_BITS)
) u_framebuffer_stream (
    .wr_clk(cam_pclk),
    .wr_en(wr_en),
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
    .frame_ready(frame_ready_vga),
    .rd_data(rd_data),
    
    .rd_addr(rd_addr),
    .vgaRed(vgaRed),
    .vgaGreen(vgaGreen),
    .vgaBlue(vgaBlue)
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

// If config_error is ON, LEDs 8/9/10 show which SCCB ACK failed:
// LED8 = device address byte ACK failed, LED9 = register address ACK failed, LED10 = data byte ACK failed.
// If config_error is OFF, LEDs 8/9/10 return to QVGA/RGB565 timing checks.
assign led[8]  = config_error_latched ? sccb_ack_fail_addr_latched : ((last_byte_count_line >= 16'd630) && (last_byte_count_line <= 16'd650));
assign led[9]  = config_error_latched ? sccb_ack_fail_reg_latched : ((last_pixel_count_line >= 16'd315) && (last_pixel_count_line <= 16'd325));
assign led[10] = config_error_latched ? sccb_ack_fail_data_latched : ((last_line_count_frame >= 16'd235) && (last_line_count_frame <= 16'd245));

assign led[11] = cam_reset_n;
assign led[12] = cam_vsync;
assign led[13] = cam_href;
assign led[14] = cam_pclk;
assign led[15] = JC[2]; // SIOD line level

endmodule