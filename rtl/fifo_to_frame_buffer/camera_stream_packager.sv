`timescale 1ns / 1ps

module camera_stream_packager #(
    parameter int H_PIXELS = 320,
    parameter int PENDING_ADDR_BITS = 5
)(
    input logic clk,
    input logic rst_n,
    input logic vsync,
    input logic href,
    input logic pixel_valid,
    input logic [15:0] rgb565_pixel,
    input logic fifo_full,
    input logic fifo_overflow,

    output logic drop_frame,
    output logic fallback_req,
    output logic wr_en,
    output logic wr_skip,
    output logic [11:0] wr_pixel,
    output logic wr_sof, //Start Of Frame
    output logic wr_sol, //Start Of Line
    output logic wr_eol, //End Of Line
    output logic skip_pixel,
    output logic pending_overflow,
    output logic [PENDING_ADDR_BITS:0] pending_count_debug
);

localparam int X_COUNT_BITS = $clog2(H_PIXELS);
localparam int PENDING_DEPTH = 1 << PENDING_ADDR_BITS;

logic [11:0] pixel_rgb444;
logic href_prev;
logic vsync_prev;

logic href_rise;
logic vsync_fall;

logic frame_pending;
logic line_pending;
logic line_done;
logic [X_COUNT_BITS-1:0] x_count;

logic token_valid;
logic token_sof;
logic token_sol;
logic token_eol;

logic pop_pending;
logic push_pending;
logic pending_can_push;
logic [2:0] pending_token;

logic [PENDING_ADDR_BITS-1:0] pending_wr_ptr;
logic [PENDING_ADDR_BITS-1:0] pending_rd_ptr;
logic [PENDING_ADDR_BITS:0] pending_count;

logic [2:0] pending_mem [PENDING_DEPTH-1:0];

assign href_rise = href & ~href_prev;
assign vsync_fall = ~vsync & vsync_prev;

assign pixel_rgb444 = {rgb565_pixel[15:12], rgb565_pixel[10:7], rgb565_pixel[4:1]};

assign token_valid = pixel_valid && !drop_frame && !line_done && (x_count < H_PIXELS);
assign token_sof = frame_pending | vsync_fall;
assign token_sol = line_pending | href_rise;
assign token_eol = (x_count == H_PIXELS-1);

assign pop_pending = (pending_count != 0) && !fifo_full;
assign pending_can_push = (pending_count < PENDING_DEPTH) || pop_pending;
assign push_pending = token_valid && ((pending_count != 0) || fifo_full);
assign pending_token = {token_sof, token_sol, token_eol};

assign fallback_req = drop_frame;
assign pending_count_debug = pending_count;

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_en <= 0;
        wr_skip <= 0;
        wr_pixel <= 0;
        wr_sof <= 0;
        wr_sol <= 0;
        wr_eol <= 0;
        skip_pixel <= 0;
        pending_overflow <= 0;
        href_prev <= 0;
        vsync_prev <= 0;
        frame_pending <= 0;
        line_pending <= 0;
        line_done <= 0;
        x_count <= 0;
        drop_frame <= 0;
        pending_wr_ptr <= 0;
        pending_rd_ptr <= 0;
        pending_count <= 0;
    
    end else begin
        href_prev <= href;
        vsync_prev <= vsync;

        wr_en <= 0;
        wr_skip <= 0;
        wr_pixel <= 0;
        wr_sof <= 0;
        wr_sol <= 0;
        wr_eol <= 0;
        skip_pixel <= 0;
        pending_overflow <= 0;

        if (vsync_fall) begin
            frame_pending <= 1;
            drop_frame <= 0;
            x_count <= 0;
            line_done <= 0;
        end

        if (href_rise) begin
            line_pending <= 1;
            line_done <= 0;
            x_count <= 0;
        end

        if (!href) line_done <= 0;

        if (fifo_overflow) begin
            drop_frame <= 1;
            pending_overflow <= 1;
        end

        if (pop_pending) begin
            wr_en <= 1;
            wr_skip <= 1;
            wr_pixel <= 0;
            {wr_sof, wr_sol, wr_eol} <= pending_mem[pending_rd_ptr];
            pending_rd_ptr <= pending_rd_ptr + 1'b1;
        end

        if (token_valid) begin
            if (push_pending) begin
                if (pending_can_push) begin
                    pending_mem[pending_wr_ptr] <= pending_token;
                    pending_wr_ptr <= pending_wr_ptr + 1'b1;
                    skip_pixel <= 1;

                end else begin
                    drop_frame <= 1;
                    pending_overflow <= 1;
                end

            end else begin
                wr_en <= 1;
                wr_skip <= 0;
                wr_pixel <= pixel_rgb444;
                wr_sof <= token_sof;
                wr_sol <= token_sol;
                wr_eol <= token_eol;
            end

            frame_pending <= 0;
            line_pending <= 0;

            if (token_eol) begin
                x_count <= 0;
                line_done <= 1;
            end else x_count <= x_count + 1'b1;
        end

        case ({pop_pending, push_pending && pending_can_push})
            2'b10: pending_count <= pending_count - 1'b1;
            2'b01: pending_count <= pending_count + 1'b1;
            default: pending_count <= pending_count;
        endcase
    end
end

endmodule
