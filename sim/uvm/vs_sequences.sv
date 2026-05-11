class vs_base_sequence extends uvm_sequence #(vs_frame_item);

    int unsigned num_frames = 2;

    `uvm_object_utils(vs_base_sequence)

    function new(string name = "vs_base_sequence");
        super.new(name);
    endfunction

    virtual task body();
        vs_frame_item item;

        for (int unsigned i = 0; i < num_frames; i++) begin
            item = vs_frame_item::type_id::create($sformatf("frame_%0d", i));
            start_item(item);

            if (!item.randomize() with {
                frame_id == i;
                bad_frame == 0;
                short_line == 0;
                short_frame == 0;
                overflow_stress == 0;
                underflow_stress == 0;
                hblank_cycles == 6;
                vblank_cycles == 60;
                pclk_half_period_ps == 20000;
            }) begin
                `uvm_fatal(get_type_name(), "Randomization failed")
            end

            finish_item(item);
        end
    endtask

endclass

class vs_smoke_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_smoke_sequence)

    function new(string name = "vs_smoke_sequence");
        super.new(name);
        num_frames = 1;
    endfunction

endclass

class vs_normal_frame_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_normal_frame_sequence)

    function new(string name = "vs_normal_frame_sequence");
        super.new(name);
        num_frames = 3;
    endfunction

endclass

class vs_compare_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_compare_sequence)

    function new(string name = "vs_compare_sequence");
        super.new(name);
        num_frames = 25;
    endfunction

    virtual task body();
        vs_frame_item item;

        for (int unsigned i = 0; i < num_frames; i++) begin
            item = vs_frame_item::type_id::create($sformatf("compare_frame_%0d", i));
            start_item(item);

            if (!item.randomize() with {
                frame_id == i;
                bad_frame == 0;
                short_line == 0;
                short_frame == 0;
                overflow_stress == 0;
                underflow_stress == 0;
                hblank_cycles inside {[4:10]};
                vblank_cycles inside {[50:90]};

                // Camera/display drift around 25 MHz.
                // 19000 ps half-period ≈ 26.3 MHz.
                // 21000 ps half-period ≈ 23.8 MHz.
                pclk_half_period_ps inside {[19000:21000]};
            }) begin
                `uvm_fatal(get_type_name(), "Randomization failed")
            end

            finish_item(item);
        end
    endtask

endclass

class vs_bad_frame_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_bad_frame_sequence)

    function new(string name = "vs_bad_frame_sequence");
        super.new(name);
        num_frames = 4;
    endfunction

    virtual task body();
        vs_frame_item item;

        for (int unsigned i = 0; i < num_frames; i++) begin
            item = vs_frame_item::type_id::create($sformatf("bad_frame_%0d", i));
            start_item(item);

            if (!item.randomize() with {
                frame_id == i;
                bad_frame == (i == 1);
                short_line == (i == 1);
                short_frame == 0;
                overflow_stress == 0;
                underflow_stress == 0;
                bad_line == 20;
                bad_pixel_count == 100;
                hblank_cycles == 8;
                vblank_cycles == 80;
                pclk_half_period_ps inside {[19000:21000]};
            }) begin
                `uvm_fatal(get_type_name(), "Randomization failed")
            end

            finish_item(item);
        end
    endtask

endclass

class vs_overflow_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_overflow_sequence)

    function new(string name = "vs_overflow_sequence");
        super.new(name);
        num_frames = 3;
    endfunction

    virtual task body();
        vs_frame_item item;

        for (int unsigned i = 0; i < num_frames; i++) begin
            item = vs_frame_item::type_id::create($sformatf("overflow_frame_%0d", i));
            start_item(item);

            if (!item.randomize() with {
                frame_id == i;
                bad_frame == 0;
                short_line == 0;
                short_frame == 0;
                overflow_stress == 1;
                underflow_stress == 0;
                hblank_cycles == 1;
                vblank_cycles == 20;

                // Faster camera stress. This is intentionally beyond normal 25 MHz.
                pclk_half_period_ps == 8000;
            }) begin
                `uvm_fatal(get_type_name(), "Randomization failed")
            end

            finish_item(item);
        end
    endtask

endclass

class vs_underflow_sequence extends vs_base_sequence;

    `uvm_object_utils(vs_underflow_sequence)

    function new(string name = "vs_underflow_sequence");
        super.new(name);
        num_frames = 3;
    endfunction

    virtual task body();
        vs_frame_item item;

        for (int unsigned i = 0; i < num_frames; i++) begin
            item = vs_frame_item::type_id::create($sformatf("underflow_frame_%0d", i));
            start_item(item);

            if (!item.randomize() with {
                frame_id == i;
                bad_frame == 0;
                short_line == 0;
                short_frame == 0;
                overflow_stress == 0;
                underflow_stress == 1;
                hblank_cycles == 40;
                vblank_cycles == 200;

                // Slower camera stress, still inside OV7670 input-clock range.
                pclk_half_period_ps == 45000;
            }) begin
                `uvm_fatal(get_type_name(), "Randomization failed")
            end

            finish_item(item);
        end
    endtask

endclass
