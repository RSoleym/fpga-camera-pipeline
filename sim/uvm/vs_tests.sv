class vs_base_test extends uvm_test;

    vs_env env;
    bit compare_mode;
    string dut_name = "dut";

    `uvm_component_utils(vs_base_test)

    function new(string name = "vs_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        void'(uvm_config_db #(bit)::get(this, "", "compare_mode", compare_mode));
        void'(uvm_config_db #(string)::get(this, "", "dut_name", dut_name));

        uvm_config_db #(bit)::set(this, "env", "compare_mode", compare_mode);
        uvm_config_db #(string)::set(this, "env", "dut_name", dut_name);

        env = vs_env::type_id::create("env", this);
    endfunction

    virtual task run_selected_sequence(
        uvm_phase phase,
        uvm_sequence #(vs_frame_item) seq,
        int unsigned post_wait_cycles = 200000
    );
        phase.raise_objection(this);

        seq.start(env.cam_agent.sequencer);

        // Let delayed FIFO/framebuffer/VGA display behaviour finish after stimulus.
        // Keep this moderate because XSim is slow with pixel-level DUTs.
        repeat (post_wait_cycles) @(posedge env.cam_agent.driver.vif.clk_25mhz);

        phase.drop_objection(this);
    endtask

endclass

class vs_smoke_test extends vs_base_test;

    `uvm_component_utils(vs_smoke_test)

    function new(string name = "vs_smoke_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_smoke_sequence seq;
        seq = vs_smoke_sequence::type_id::create("seq");
        run_selected_sequence(phase, seq, 200000);
    endtask

endclass

class vs_normal_frame_test extends vs_base_test;

    `uvm_component_utils(vs_normal_frame_test)

    function new(string name = "vs_normal_frame_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_normal_frame_sequence seq;
        seq = vs_normal_frame_sequence::type_id::create("seq");
        run_selected_sequence(phase, seq, 300000);
    endtask

endclass

class vs_bad_frame_test extends vs_base_test;

    `uvm_component_utils(vs_bad_frame_test)

    function new(string name = "vs_bad_frame_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_bad_frame_sequence seq;
        seq = vs_bad_frame_sequence::type_id::create("seq");
        run_selected_sequence(phase, seq, 400000);
    endtask

endclass

class vs_overflow_test extends vs_base_test;

    `uvm_component_utils(vs_overflow_test)

    function new(string name = "vs_overflow_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_overflow_sequence seq;
        seq = vs_overflow_sequence::type_id::create("seq");
        run_selected_sequence(phase, seq, 400000);
    endtask

endclass

class vs_underflow_test extends vs_base_test;

    `uvm_component_utils(vs_underflow_test)

    function new(string name = "vs_underflow_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_underflow_sequence seq;
        seq = vs_underflow_sequence::type_id::create("seq");
        run_selected_sequence(phase, seq, 500000);
    endtask

endclass

class vs_compare_test extends vs_base_test;

    `uvm_component_utils(vs_compare_test)

    function new(string name = "vs_compare_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        vs_compare_sequence seq;
        seq = vs_compare_sequence::type_id::create("seq");

        // Drives 25 camera frames and waits long enough to analyze 25 VGA frames.
        // 12,000,000 cycles at 25 MHz = 480 ms post-stimulus wait.
        run_selected_sequence(phase, seq, 12000000);
    endtask

endclass
