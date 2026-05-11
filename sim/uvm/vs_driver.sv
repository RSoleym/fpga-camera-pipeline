class vs_driver extends uvm_driver #(vs_frame_item);

    virtual vs_uvm_if vif;

    `uvm_component_utils(vs_driver)

    function new(string name = "vs_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db #(virtual vs_uvm_if)::get(this, "", "driver_vif", vif)) begin
            `uvm_fatal(get_type_name(), "driver_vif was not set")
        end
    endfunction

    task run_phase(uvm_phase phase);
        vs_frame_item item;

        init_camera_bus();
        wait_for_dut_ready();

        forever begin
            seq_item_port.get_next_item(item);
            drive_frame(item);
            seq_item_port.item_done();
        end
    endtask

    task init_camera_bus();
        vif.cam_pclk = 0;
        vif.cam_vsync = 1;
        vif.cam_href = 0;
        vif.cam_data = 0;
        vif.input_frame_id = 0;
    endtask

    task wait_for_dut_ready();
        wait (vif.rst_n === 1'b1);

        repeat (20) drive_pclk_cycle(20000);

        if (vif.capture_enable !== 1'b1) begin
            `uvm_info(get_type_name(), "Waiting for capture_enable", UVM_LOW)
            wait (vif.capture_enable === 1'b1);
        end

        repeat (10) drive_pclk_cycle(20000);
    endtask

    task drive_pclk_cycle(input int unsigned half_period_ps);
        #(real'(half_period_ps) / 1000.0) vif.cam_pclk = 1;
        #(real'(half_period_ps) / 1000.0) vif.cam_pclk = 0;
    endtask

    task drive_byte(input logic [7:0] data, input int unsigned half_period_ps);
        vif.cam_data = data;
        drive_pclk_cycle(half_period_ps);
    endtask

    task drive_frame(vs_frame_item item);
        int unsigned line_pixels;
        int unsigned frame_lines;
        logic [15:0] rgb565;

        `uvm_info(get_type_name(),
            $sformatf("Driving frame %0d with camera half-period %0d ps",
            item.frame_id, item.pclk_half_period_ps), UVM_LOW)

        vif.input_frame_id = item.frame_id;
        vif.cam_vsync = 1;
        vif.cam_href = 0;

        repeat (item.vblank_cycles) drive_pclk_cycle(item.pclk_half_period_ps);

        // Falling VSYNC starts a frame in ov7670_capture.
        vif.cam_vsync = 0;
        repeat (4) drive_pclk_cycle(item.pclk_half_period_ps);

        frame_lines = item.short_frame ? (item.height / 2) : item.height;

        for (int unsigned y = 0; y < frame_lines; y++) begin
            line_pixels = item.width;

            if (item.bad_frame && item.short_line && (y == item.bad_line)) begin
                line_pixels = item.bad_pixel_count;
            end

            vif.cam_href = 1;

            for (int unsigned x = 0; x < line_pixels; x++) begin
                rgb565 = item.get_rgb565(x, y);

                drive_byte(rgb565[15:8], item.pclk_half_period_ps);
                drive_byte(rgb565[7:0], item.pclk_half_period_ps);
            end

            vif.cam_href = 0;
            repeat (item.hblank_cycles) drive_pclk_cycle(item.pclk_half_period_ps);
        end

        vif.cam_href = 0;
        vif.cam_vsync = 1;

        repeat (item.vblank_cycles) drive_pclk_cycle(item.pclk_half_period_ps);
    endtask

endclass
