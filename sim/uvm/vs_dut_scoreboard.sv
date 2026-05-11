class vs_dut_scoreboard extends uvm_component;

    uvm_analysis_imp #(vs_obs_item, vs_dut_scoreboard) analysis_export;

    int unsigned write_count;
    int unsigned frame_ready_count;
    int unsigned mismatch_count;
    int unsigned out_of_range_count;
    int unsigned out_of_order_count;
    int unsigned frame_bad_count;
    int unsigned line_error_count;
    int unsigned overflow_count;
    int unsigned underflow_count;
    int unsigned drop_frame_count;
    int unsigned skip_pixel_count;

    bit [16:0] last_wr_addr;
    bit saw_first_write;
    string dut_name = "dut";

    localparam int FRAME_WIDTH = 320;
    localparam int FRAME_HEIGHT = 240;
    localparam int FRAME_PIXELS = FRAME_WIDTH * FRAME_HEIGHT;

    `uvm_component_utils(vs_dut_scoreboard)

    function new(string name = "vs_dut_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        analysis_export = new("analysis_export", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        void'(uvm_config_db #(string)::get(this, "", "dut_name", dut_name));
    endfunction

    function automatic logic [11:0] expected_rgb444(input int unsigned frame_id, input int unsigned addr);
        int unsigned x;
        int unsigned y;
        logic [3:0] r4;
        logic [3:0] g4;
        logic [3:0] b4;
        logic [3:0] fid_low;
        logic [3:0] fid_high;

        x = addr % FRAME_WIDTH;
        y = addr / FRAME_WIDTH;

        fid_low = frame_id[3:0];
        fid_high = frame_id[5:2];

        r4 = fid_low ^ x[7:4];
        g4 = fid_high ^ y[7:4];
        b4 = fid_low ^ fid_high ^ x[6:3] ^ y[6:3];

        return {r4, g4, b4};
    endfunction

    function void write(vs_obs_item obs);
        logic [11:0] expected_pixel;

        if (obs.dut_name != "") dut_name = obs.dut_name;

        if (obs.wr_en) begin
            write_count++;

            if (obs.wr_addr >= FRAME_PIXELS) begin
                out_of_range_count++;
                `uvm_error(get_type_name(), $sformatf("%s write address out of range: %0d", dut_name, obs.wr_addr))
            end else begin
                expected_pixel = expected_rgb444(obs.frame_id, obs.wr_addr);

                if (obs.wr_data !== expected_pixel) begin
                    mismatch_count++;
                    if (mismatch_count <= 20) begin
                        `uvm_error(get_type_name(), $sformatf("%s pixel mismatch frame=%0d addr=%0d exp=%03h got=%03h",
                                   dut_name, obs.frame_id, obs.wr_addr, expected_pixel, obs.wr_data))
                    end
                end
            end

            if (saw_first_write && obs.wr_addr != 0 && obs.wr_addr != (last_wr_addr + 1)) begin
                out_of_order_count++;
            end

            saw_first_write = 1;
            last_wr_addr = obs.wr_addr;
        end

        if (obs.frame_ready) frame_ready_count++;
        if (obs.frame_bad) frame_bad_count++;
        if (obs.line_error) line_error_count++;
        if (obs.fifo_overflow) overflow_count++;
        if (obs.fifo_underflow || obs.underflow_event) underflow_count++;
        if (obs.drop_frame) drop_frame_count++;
        if (obs.skip_pixel) skip_pixel_count++;
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);

        `uvm_info(get_type_name(), $sformatf("%s DUT SCOREBOARD SUMMARY", dut_name), UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("writes=%0d frame_ready=%0d mismatches=%0d out_of_range=%0d out_of_order=%0d",
                  write_count, frame_ready_count, mismatch_count, out_of_range_count, out_of_order_count), UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("frame_bad=%0d line_error=%0d overflow=%0d underflow=%0d dropped=%0d skipped=%0d",
                  frame_bad_count, line_error_count, overflow_count, underflow_count, drop_frame_count, skip_pixel_count), UVM_NONE)

        if (mismatch_count == 0 && out_of_range_count == 0) begin
            `uvm_info(get_type_name(), "DUT functionality check PASSED", UVM_NONE)
        end else begin
            `uvm_error(get_type_name(), "DUT functionality check FAILED")
        end
    endfunction

endclass
