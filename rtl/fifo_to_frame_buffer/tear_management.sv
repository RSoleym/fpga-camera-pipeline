`timescale 1ns / 1ps

module tear_management #(
    parameter int FRAME_WIDTH = 320,
    parameter int FRAME_HEIGHT = 240,
    parameter int FIFO_ADDR_BITS = 15,
    parameter int VGA_ACTIVE_V = 480,
    parameter int VGA_TOTAL_V = 525,
    parameter int LOW_WATERMARK = 4096,
    parameter int START_WATERMARK = 12288,
    parameter int HIGH_WATERMARK = 20480,
    parameter int FORCE_RELEASE_WATERMARK = 28672,
    parameter int CRITICAL_WATERMARK = 31744,
    parameter int MAX_PAUSE_CYCLES = 24000,
    parameter int SAFE_MARGIN_LINES = 14,
    parameter int MID_SAFE_MARGIN_LINES = 10,
    parameter int MIN_SAFE_MARGIN_LINES = 6,
    parameter int FORCE_SAFE_MARGIN_LINES = 4,
    parameter int START_ACTIVE_Y = 400,
    parameter int START_BLANK_LAST_Y = 524
)(
    input logic clk,
    input logic rst_n,

    input logic stream_valid,
    input logic stream_skip,
    input logic [11:0] stream_pixel,
    input logic stream_sof,
    input logic stream_sol,
    input logic stream_eol,

    output logic stream_ready,

    output logic managed_valid,
    output logic managed_skip,
    output logic [11:0] managed_pixel,
    output logic managed_sof,
    output logic managed_sol,
    output logic managed_eol,

    input logic managed_ready,

    input logic [9:0] vga_y,
    input logic active_video,

    input logic [FIFO_ADDR_BITS:0] fifo_level,
    input logic fifo_almost_full,
    input logic fifo_overflow,

    output logic pause_active,
    output logic emergency_write,
    output logic drop_frame,
    output logic [15:0] pause_count_debug,
    output logic [9:0] managed_debug_y
);

localparam int X_BITS = $clog2(FRAME_WIDTH);
localparam int Y_BITS = $clog2(FRAME_HEIGHT);

logic [X_BITS-1:0] token_x;
logic [Y_BITS-1:0] token_y;
logic [Y_BITS:0] vga_camera_y;
logic [Y_BITS:0] token_y_ext;
logic [Y_BITS:0] line_gap;
logic [Y_BITS:0] dynamic_margin_lines;
logic [9:0] dynamic_start_y;
logic [15:0] dynamic_max_pause;

logic vga_active_frame;
logic vga_vertical_blank;
logic vga_late_active;
logic vga_safe_blank;
logic safe_start_window;
logic line_start_token;
logic write_behind_vga;
logic near_read_line;
logic fifo_start_ready;
logic fifo_high;
logic fifo_force_release;
logic fifo_critical;
logic start_release;
logic line_release;
logic fifo_release;
logic start_needs_wait;
logic unsafe_line_start;
logic pause_request;
logic should_pause;
logic accept_token;
logic pass_token;

logic [15:0] pause_count;

assign fifo_start_ready = (fifo_level >= START_WATERMARK);
assign fifo_high = (fifo_level >= HIGH_WATERMARK);
assign fifo_force_release = (fifo_level >= FORCE_RELEASE_WATERMARK);
assign fifo_critical = (fifo_level >= CRITICAL_WATERMARK);
assign vga_active_frame = (vga_y < VGA_ACTIVE_V);
assign vga_vertical_blank = (vga_y >= VGA_ACTIVE_V) && (vga_y < VGA_TOTAL_V);
assign vga_late_active = vga_active_frame && (vga_y >= dynamic_start_y);
assign vga_safe_blank = vga_vertical_blank && (vga_y <= START_BLANK_LAST_Y);
assign safe_start_window = vga_late_active || vga_safe_blank;

assign token_y_ext = {1'b0, token_y};
assign line_start_token = stream_sof || stream_sol || (token_x == 0);

always_comb begin
    if (!vga_active_frame) vga_camera_y = FRAME_HEIGHT;
    else vga_camera_y = vga_y >> 1;
end

always_comb begin
    if (!vga_active_frame) line_gap = SAFE_MARGIN_LINES;
    else if (vga_camera_y >= token_y_ext) line_gap = vga_camera_y - token_y_ext;
    else line_gap = token_y_ext - vga_camera_y;
end

always_comb begin //higher FIFO level starts earlier because the FIFO has more buffered lead
    if (fifo_force_release) dynamic_start_y = START_ACTIVE_Y - 120;
    else if (fifo_high) dynamic_start_y = START_ACTIVE_Y - 80;
    else if (fifo_start_ready) dynamic_start_y = START_ACTIVE_Y;
    else dynamic_start_y = START_ACTIVE_Y + 20;
end

always_comb begin //low FIFO level  -> safer/larger gap, high FIFO level -> smaller gap so old frames do not get held too long
    if (fifo_force_release) dynamic_margin_lines = FORCE_SAFE_MARGIN_LINES;
    else if (fifo_high) dynamic_margin_lines = MIN_SAFE_MARGIN_LINES;
    else if (fifo_start_ready) dynamic_margin_lines = MID_SAFE_MARGIN_LINES;
    else dynamic_margin_lines = SAFE_MARGIN_LINES;

end

always_comb begin
    if (fifo_force_release) dynamic_max_pause = MAX_PAUSE_CYCLES >> 2;
    else if (fifo_high) dynamic_max_pause = MAX_PAUSE_CYCLES >> 1;
    else dynamic_max_pause = MAX_PAUSE_CYCLES;
end


assign write_behind_vga = vga_active_frame && (vga_camera_y >= token_y_ext);
assign near_read_line = write_behind_vga && (line_gap < dynamic_margin_lines);
assign start_release = (fifo_start_ready && safe_start_window) ||fifo_force_release || fifo_critical || (pause_count >= dynamic_max_pause);
assign line_release = fifo_force_release || fifo_critical || (pause_count >= dynamic_max_pause);

assign start_needs_wait = stream_sof && !start_release;
assign unsafe_line_start = !stream_sof && line_start_token && near_read_line;
assign pause_request = start_needs_wait || unsafe_line_start;
assign fifo_release = stream_sof ? start_release : line_release;

assign should_pause = stream_valid && pause_request && !fifo_release;

assign pause_active = should_pause;
assign emergency_write = stream_valid && pause_request && fifo_release;

assign stream_ready = should_pause ? 0 : managed_ready;

assign pass_token = stream_valid && !should_pause;
assign managed_valid = pass_token;
assign managed_skip = stream_skip;
assign managed_pixel = stream_pixel;
assign managed_sof = stream_sof;
assign managed_sol = stream_sol;
assign managed_eol = stream_eol;

assign accept_token = stream_valid && stream_ready;
assign pause_count_debug = pause_count;
assign managed_debug_y = token_y;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        token_x <= 0;
        token_y <= 0;
        pause_count <= 0;
        drop_frame <= 0;

    end else begin
        drop_frame <= 0;

        if (should_pause) pause_count <= pause_count + 1;
        else if (accept_token) pause_count <= 0;      

        if (accept_token) begin
            if (stream_sof) begin
                token_x <= 0;
                token_y <= 0;
            end

            if (stream_eol) begin
                token_x <= 0;

                if (token_y == FRAME_HEIGHT-1) token_y <= 0;
                else token_y <= token_y + 1'b1;

            end else begin
                if (stream_sof || stream_sol) token_x <= 1;
                else token_x <= token_x + 1'b1;            
            end
        end
    end
end

endmodule
