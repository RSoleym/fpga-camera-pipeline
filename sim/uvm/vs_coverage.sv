class vs_coverage extends uvm_subscriber #(vs_obs_item);

    bit wr_en_cp;
    bit frame_ready_cp;
    bit frame_bad_cp;
    bit line_error_cp;
    bit fifo_overflow_cp;
    bit fifo_underflow_cp;
    bit underflow_event_cp;
    bit drop_frame_cp;
    bit skip_pixel_cp;
    bit vga_frame_start_cp;
    bit vga_sample_cp;
    int unsigned addr_bucket;
    int unsigned vga_x_bucket;
    int unsigned vga_y_bucket;

    covergroup vs_cg;
        option.per_instance = 1;

        cp_wr_en: coverpoint wr_en_cp;
        cp_frame_ready: coverpoint frame_ready_cp;
        cp_frame_bad: coverpoint frame_bad_cp;
        cp_line_error: coverpoint line_error_cp;
        cp_overflow: coverpoint fifo_overflow_cp;
        cp_underflow: coverpoint fifo_underflow_cp;
        cp_underflow_event: coverpoint underflow_event_cp;
        cp_drop_frame: coverpoint drop_frame_cp;
        cp_skip_pixel: coverpoint skip_pixel_cp;
        cp_vga_frame_start: coverpoint vga_frame_start_cp;
        cp_vga_sample: coverpoint vga_sample_cp;

        cp_addr_region: coverpoint addr_bucket iff (wr_en_cp) {
            bins first_pixel = {0};
            bins early = {[1:1023]};
            bins middle = {[1024:76000]};
            bins last_pixels = {[76001:76799]};
        }

        cp_vga_x_bucket: coverpoint vga_x_bucket iff (vga_sample_cp) {
            bins left = {[0:159]};
            bins mid_left = {[160:319]};
            bins mid_right = {[320:479]};
            bins right = {[480:639]};
        }

        cp_vga_y_bucket: coverpoint vga_y_bucket iff (vga_sample_cp) {
            bins top = {[0:119]};
            bins mid_top = {[120:239]};
            bins mid_bottom = {[240:359]};
            bins bottom = {[360:479]};
        }

        cx_error_events: cross cp_frame_bad, cp_line_error, cp_overflow, cp_underflow_event;
        cx_display_space: cross cp_vga_sample, cp_vga_x_bucket, cp_vga_y_bucket;
    endgroup

    `uvm_component_utils(vs_coverage)

    function new(string name = "vs_coverage", uvm_component parent = null);
        super.new(name, parent);
        vs_cg = new();
    endfunction

    function void write(vs_obs_item t);
        wr_en_cp = t.wr_en;
        frame_ready_cp = t.frame_ready;
        frame_bad_cp = t.frame_bad;
        line_error_cp = t.line_error;
        fifo_overflow_cp = t.fifo_overflow;
        fifo_underflow_cp = t.fifo_underflow;
        underflow_event_cp = t.underflow_event;
        drop_frame_cp = t.drop_frame;
        skip_pixel_cp = t.skip_pixel;
        vga_frame_start_cp = t.vga_frame_start;
        vga_sample_cp = t.vga_sample;
        addr_bucket = t.wr_addr;
        vga_x_bucket = t.x;
        vga_y_bucket = t.y;

        vs_cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info(get_type_name(), $sformatf("VS functional coverage = %.2f%%", vs_cg.get_coverage()), UVM_NONE)
    endfunction

endclass
