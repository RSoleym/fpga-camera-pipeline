class vs_monitor extends uvm_component;

    virtual vs_uvm_if vif;
    uvm_analysis_port #(vs_obs_item) ap;

    string dut_name = "dut";
    int unsigned write_cycle_count;
    int unsigned display_cycle_count;

    int unsigned output_frame_id;
    bit seen_first_write;

    bit frame_ready_d;
    bit frame_bad_d;
    bit line_error_d;
    bit fifo_overflow_d;
    bit fifo_underflow_d;
    bit underflow_event_d;
    bit drop_frame_d;
    bit skip_pixel_d;

    `uvm_component_utils(vs_monitor)

    function new(string name = "vs_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db #(virtual vs_uvm_if)::get(this, "", "mon_vif", vif)) begin
            `uvm_fatal(get_type_name(), "mon_vif was not set")
        end

        void'(uvm_config_db #(string)::get(this, "", "dut_name", dut_name));
    endfunction

    task run_phase(uvm_phase phase);
        write_cycle_count = 0;
        display_cycle_count = 0;
        output_frame_id = 0;
        seen_first_write = 0;

        frame_ready_d = 0;
        frame_bad_d = 0;
        line_error_d = 0;
        fifo_overflow_d = 0;
        fifo_underflow_d = 0;
        underflow_event_d = 0;
        drop_frame_d = 0;
        skip_pixel_d = 0;

        wait (vif.rst_n === 1'b1);

        fork
            monitor_write_side();
            monitor_display_side();
        join
    endtask

    task monitor_write_side();
        vs_obs_item obs;

        forever begin
            @(vif.wr_cb);
            write_cycle_count++;

            // The driver frame_id is not safe for delayed FIFO output.
            // The monitor creates an output frame_id based on actual framebuffer writes.
            if ((vif.wr_cb.wr_en === 1'b1) && (vif.wr_cb.wr_addr == 17'd0)) begin
                if (!seen_first_write) begin
                    seen_first_write = 1;
                    output_frame_id = 0;
                end else begin
                    output_frame_id++;
                end
            end

            obs = vs_obs_item::type_id::create("write_obs");
            obs.dut_name = dut_name;
            obs.frame_id = output_frame_id;
            obs.cycle_count = write_cycle_count;

            obs.wr_en = vif.wr_cb.wr_en;
            obs.wr_addr = vif.wr_cb.wr_addr;
            obs.wr_data = vif.wr_cb.wr_data;

            obs.frame_ready = vif.wr_cb.frame_ready && !frame_ready_d;
            obs.frame_bad = vif.wr_cb.frame_bad && !frame_bad_d;
            obs.line_error = vif.wr_cb.line_error && !line_error_d;
            obs.fifo_full = vif.wr_cb.fifo_full;
            obs.fifo_empty = vif.wr_cb.fifo_empty;
            obs.fifo_overflow = vif.wr_cb.fifo_overflow && !fifo_overflow_d;
            obs.fifo_underflow = vif.wr_cb.fifo_underflow && !fifo_underflow_d;
            obs.underflow_event = vif.wr_cb.underflow_event && !underflow_event_d;
            obs.drop_frame = vif.wr_cb.drop_frame && !drop_frame_d;
            obs.skip_pixel = vif.wr_cb.skip_pixel && !skip_pixel_d;

            if (obs.wr_en || obs.frame_ready || obs.frame_bad || obs.line_error ||
                obs.fifo_overflow || obs.fifo_underflow || obs.underflow_event ||
                obs.drop_frame || obs.skip_pixel) begin
                ap.write(obs);
            end

            frame_ready_d = vif.wr_cb.frame_ready;
            frame_bad_d = vif.wr_cb.frame_bad;
            line_error_d = vif.wr_cb.line_error;
            fifo_overflow_d = vif.wr_cb.fifo_overflow;
            fifo_underflow_d = vif.wr_cb.fifo_underflow;
            underflow_event_d = vif.wr_cb.underflow_event;
            drop_frame_d = vif.wr_cb.drop_frame;
            skip_pixel_d = vif.wr_cb.skip_pixel;
        end
    endtask

    task monitor_display_side();
        vs_obs_item obs;

        forever begin
            @(vif.mon_cb);
            display_cycle_count++;

            obs = vs_obs_item::type_id::create("display_obs");
            obs.dut_name = dut_name;
            obs.frame_id = output_frame_id;
            obs.cycle_count = display_cycle_count;

            obs.active_video = vif.mon_cb.active_video;
            obs.x = vif.mon_cb.x;
            obs.y = vif.mon_cb.y;
            obs.vga_pixel = {vif.mon_cb.vgaRed, vif.mon_cb.vgaGreen, vif.mon_cb.vgaBlue};
            obs.hsync = vif.mon_cb.Hsync;
            obs.vsync = vif.mon_cb.Vsync;

            // Start of visible VGA frame.
            obs.vga_frame_start = (vif.mon_cb.active_video === 1'b1) &&
                                  (vif.mon_cb.x == 10'd0) &&
                                  (vif.mon_cb.y == 10'd0);

            // Sample 10 x 8 points per VGA frame instead of every pixel.
            // This keeps XSim much faster but still catches mixed-frame display behaviour.
            obs.vga_sample = (vif.mon_cb.active_video === 1'b1) &&
                             (vif.mon_cb.frame_ready === 1'b1) &&
                             (vif.mon_cb.x[5:0] == 6'd0) &&
                             (vif.mon_cb.y[5:0] == 6'd0);

            if (obs.vga_frame_start || obs.vga_sample) begin
                ap.write(obs);
            end
        end
    endtask

endclass
