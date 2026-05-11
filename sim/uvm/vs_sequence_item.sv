class vs_frame_item extends uvm_sequence_item;

    rand int unsigned frame_id;
    rand int unsigned width;
    rand int unsigned height;
    rand int unsigned hblank_cycles;
    rand int unsigned vblank_cycles;

    // Camera PCLK half period in ps.
    // 20000 ps = 20 ns half period = 25 MHz PCLK.
    rand int unsigned pclk_half_period_ps;

    rand bit bad_frame;
    rand bit short_line;
    rand bit short_frame;
    rand bit overflow_stress;
    rand bit underflow_stress;

    rand int unsigned bad_line;
    rand int unsigned bad_pixel_count;

    constraint c_size {
        width == 320;
        height == 240;
    }

    constraint c_timing {
        hblank_cycles inside {[1:40]};
        vblank_cycles inside {[20:250]};
        pclk_half_period_ps inside {[5000:50000]};
    }

    constraint c_bad {
        bad_line < height;
        bad_pixel_count inside {[1:319]};
    }

    `uvm_object_utils_begin(vs_frame_item)
        `uvm_field_int(frame_id, UVM_ALL_ON)
        `uvm_field_int(width, UVM_ALL_ON)
        `uvm_field_int(height, UVM_ALL_ON)
        `uvm_field_int(hblank_cycles, UVM_ALL_ON)
        `uvm_field_int(vblank_cycles, UVM_ALL_ON)
        `uvm_field_int(pclk_half_period_ps, UVM_ALL_ON)
        `uvm_field_int(bad_frame, UVM_ALL_ON)
        `uvm_field_int(short_line, UVM_ALL_ON)
        `uvm_field_int(short_frame, UVM_ALL_ON)
        `uvm_field_int(overflow_stress, UVM_ALL_ON)
        `uvm_field_int(underflow_stress, UVM_ALL_ON)
        `uvm_field_int(bad_line, UVM_ALL_ON)
        `uvm_field_int(bad_pixel_count, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "vs_frame_item");
        super.new(name);

        frame_id = 0;
        width = 320;
        height = 240;
        hblank_cycles = 6;
        vblank_cycles = 60;
        pclk_half_period_ps = 20000;
        bad_frame = 0;
        short_line = 0;
        short_frame = 0;
        overflow_stress = 0;
        underflow_stress = 0;
        bad_line = 0;
        bad_pixel_count = 160;
    endfunction

    // Strong visible frame-ID pattern.
    // The previous pattern changed mostly in low bits, which made VGA-frame
    // inference weak after RGB565 -> RGB444 truncation.
    function automatic logic [15:0] get_rgb565(input int unsigned x, input int unsigned y);
        logic [3:0] r4;
        logic [3:0] g4;
        logic [3:0] b4;
        logic [4:0] r5;
        logic [5:0] g6;
        logic [4:0] b5;
        logic [3:0] fid_low;
        logic [3:0] fid_high;

        fid_low = frame_id[3:0];
        fid_high = frame_id[5:2];

        r4 = fid_low ^ x[7:4];
        g4 = fid_high ^ y[7:4];
        b4 = fid_low ^ fid_high ^ x[6:3] ^ y[6:3];

        r5 = {r4, 1'b0};
        g6 = {g4, 2'b00};
        b5 = {b4, 1'b0};

        return {r5, g6, b5};
    endfunction

    function automatic logic [11:0] get_rgb444(input int unsigned x, input int unsigned y);
        logic [15:0] rgb565;
        rgb565 = get_rgb565(x, y);
        return {rgb565[15:12], rgb565[10:7], rgb565[4:1]};
    endfunction

endclass

class vs_obs_item extends uvm_sequence_item;

    string dut_name;
    int unsigned frame_id;
    int unsigned cycle_count;

    bit wr_en;
    bit [16:0] wr_addr;
    bit [11:0] wr_data;

    bit active_video;
    bit [9:0] x;
    bit [9:0] y;
    bit [11:0] vga_pixel;
    bit hsync;
    bit vsync;

    bit vga_frame_start;
    bit vga_sample;

    bit frame_ready;
    bit frame_bad;
    bit line_error;
    bit fifo_full;
    bit fifo_empty;
    bit fifo_overflow;
    bit fifo_underflow;
    bit underflow_event;
    bit drop_frame;
    bit skip_pixel;

    `uvm_object_utils_begin(vs_obs_item)
        `uvm_field_string(dut_name, UVM_ALL_ON)
        `uvm_field_int(frame_id, UVM_ALL_ON)
        `uvm_field_int(cycle_count, UVM_ALL_ON)
        `uvm_field_int(wr_en, UVM_ALL_ON)
        `uvm_field_int(wr_addr, UVM_ALL_ON)
        `uvm_field_int(wr_data, UVM_ALL_ON)
        `uvm_field_int(active_video, UVM_ALL_ON)
        `uvm_field_int(x, UVM_ALL_ON)
        `uvm_field_int(y, UVM_ALL_ON)
        `uvm_field_int(vga_pixel, UVM_ALL_ON)
        `uvm_field_int(hsync, UVM_ALL_ON)
        `uvm_field_int(vsync, UVM_ALL_ON)
        `uvm_field_int(vga_frame_start, UVM_ALL_ON)
        `uvm_field_int(vga_sample, UVM_ALL_ON)
        `uvm_field_int(frame_ready, UVM_ALL_ON)
        `uvm_field_int(frame_bad, UVM_ALL_ON)
        `uvm_field_int(line_error, UVM_ALL_ON)
        `uvm_field_int(fifo_full, UVM_ALL_ON)
        `uvm_field_int(fifo_empty, UVM_ALL_ON)
        `uvm_field_int(fifo_overflow, UVM_ALL_ON)
        `uvm_field_int(fifo_underflow, UVM_ALL_ON)
        `uvm_field_int(underflow_event, UVM_ALL_ON)
        `uvm_field_int(drop_frame, UVM_ALL_ON)
        `uvm_field_int(skip_pixel, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "vs_obs_item");
        super.new(name);
    endfunction

endclass
