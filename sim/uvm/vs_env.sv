class vs_env extends uvm_env;

    vs_agent cam_agent;
    vs_monitor buffer_monitor;
    vs_monitor fifo_monitor;
    vs_dut_scoreboard dut_scoreboard;
    vs_compare_scoreboard compare_scoreboard;
    vs_coverage buffer_coverage;
    vs_coverage fifo_coverage;

    bit compare_mode;
    string dut_name = "dut";

    `uvm_component_utils(vs_env)

    function new(string name = "vs_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        void'(uvm_config_db #(bit)::get(this, "", "compare_mode", compare_mode));
        void'(uvm_config_db #(string)::get(this, "", "dut_name", dut_name));

        cam_agent = vs_agent::type_id::create("cam_agent", this);
        buffer_monitor = vs_monitor::type_id::create("buffer_monitor", this);
        buffer_coverage = vs_coverage::type_id::create("buffer_coverage", this);

        uvm_config_db #(string)::set(this, "buffer_monitor", "dut_name", compare_mode ? "buffer" : dut_name);

        if (compare_mode) begin
            fifo_monitor = vs_monitor::type_id::create("fifo_monitor", this);
            fifo_coverage = vs_coverage::type_id::create("fifo_coverage", this);
            compare_scoreboard = vs_compare_scoreboard::type_id::create("compare_scoreboard", this);
            uvm_config_db #(string)::set(this, "fifo_monitor", "dut_name", "fifo");
        end else begin
            dut_scoreboard = vs_dut_scoreboard::type_id::create("dut_scoreboard", this);
            uvm_config_db #(string)::set(this, "dut_scoreboard", "dut_name", dut_name);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (compare_mode) begin
            buffer_monitor.ap.connect(compare_scoreboard.buffer_export);
            fifo_monitor.ap.connect(compare_scoreboard.fifo_export);
            buffer_monitor.ap.connect(buffer_coverage.analysis_export);
            fifo_monitor.ap.connect(fifo_coverage.analysis_export);
        end else begin
            buffer_monitor.ap.connect(dut_scoreboard.analysis_export);
            buffer_monitor.ap.connect(buffer_coverage.analysis_export);
        end
    endfunction

endclass
