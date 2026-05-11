`uvm_analysis_imp_decl(_buffer)
`uvm_analysis_imp_decl(_fifo)

class vs_compare_scoreboard extends uvm_component;

    uvm_analysis_imp_buffer #(vs_obs_item, vs_compare_scoreboard) buffer_export;
    uvm_analysis_imp_fifo #(vs_obs_item, vs_compare_scoreboard) fifo_export;

    localparam int FRAME_WIDTH = 320;
    localparam int FRAME_HEIGHT = 240;
    localparam int FRAME_PIXELS = FRAME_WIDTH * FRAME_HEIGHT;
    localparam int MAX_TRACK_FRAMES = 64;
    localparam int TARGET_ANALYZED_VGA_FRAMES = 25;
    localparam int MIN_DISPLAY_SAMPLES = 40;
    localparam int TEAR_SECONDARY_SAMPLE_MIN = 4;

    int unsigned buffer_writes;
    int unsigned fifo_writes;
    int unsigned buffer_mismatch;
    int unsigned fifo_mismatch;
    int unsigned buffer_completed_frames;
    int unsigned fifo_completed_frames;
    int unsigned buffer_frame_write_count[int unsigned];
    int unsigned fifo_frame_write_count[int unsigned];
    int unsigned buffer_frame_complete_cycle[int unsigned];
    int unsigned fifo_frame_complete_cycle[int unsigned];
    bit buffer_frame_complete_seen[int unsigned];
    bit fifo_frame_complete_seen[int unsigned];

    int unsigned buffer_bad;
    int unsigned fifo_bad;
    int unsigned buffer_overflow;
    int unsigned fifo_overflow;
    int unsigned buffer_underflow;
    int unsigned fifo_underflow;
    int unsigned buffer_drop;
    int unsigned fifo_drop;
    int unsigned buffer_skip;
    int unsigned fifo_skip;

    bit buffer_vga_started;
    int unsigned buffer_vga_total;
    int unsigned buffer_vga_analyzed;
    int unsigned buffer_vga_clean;
    int unsigned buffer_vga_torn;
    int unsigned buffer_vga_corrupt;
    int unsigned buffer_vga_repeated;
    int unsigned buffer_cur_start_cycle;
    int unsigned buffer_cur_samples;
    int unsigned buffer_cur_unknown;
    int unsigned buffer_cur_row_switches;
    int unsigned buffer_cur_first_tear_y;
    int unsigned buffer_cur_count[int unsigned];
    bit buffer_cur_has_valid;
    int unsigned buffer_cur_last_frame_id;
    int unsigned buffer_cur_last_y;
    bit buffer_have_last_display;
    int unsigned buffer_last_display_frame_id;
    bit buffer_displayed_once[int unsigned];
    int unsigned buffer_first_display_cycle[int unsigned];
    bit buffer_delay_seen[int unsigned];
    int unsigned buffer_display_delay_min;
    int unsigned buffer_display_delay_max;
    longint unsigned buffer_display_delay_sum;
    int unsigned buffer_display_delay_count;

    bit fifo_vga_started;
    int unsigned fifo_vga_total;
    int unsigned fifo_vga_analyzed;
    int unsigned fifo_vga_clean;
    int unsigned fifo_vga_torn;
    int unsigned fifo_vga_corrupt;
    int unsigned fifo_vga_repeated;
    int unsigned fifo_cur_start_cycle;
    int unsigned fifo_cur_samples;
    int unsigned fifo_cur_unknown;
    int unsigned fifo_cur_row_switches;
    int unsigned fifo_cur_first_tear_y;
    int unsigned fifo_cur_count[int unsigned];
    bit fifo_cur_has_valid;
    int unsigned fifo_cur_last_frame_id;
    int unsigned fifo_cur_last_y;
    bit fifo_have_last_display;
    int unsigned fifo_last_display_frame_id;
    bit fifo_displayed_once[int unsigned];
    int unsigned fifo_first_display_cycle[int unsigned];
    bit fifo_delay_seen[int unsigned];
    int unsigned fifo_display_delay_min;
    int unsigned fifo_display_delay_max;
    longint unsigned fifo_display_delay_sum;
    int unsigned fifo_display_delay_count;

    longint unsigned buffer_torn_affected_lines_sum;
    longint unsigned fifo_torn_affected_lines_sum;
    longint unsigned buffer_first_tear_y_sum;
    longint unsigned fifo_first_tear_y_sum;
    longint unsigned buffer_row_switch_sum;
    longint unsigned fifo_row_switch_sum;
    int unsigned buffer_first_tear_y_min;
    int unsigned buffer_first_tear_y_max;
    int unsigned fifo_first_tear_y_min;
    int unsigned fifo_first_tear_y_max;

    `uvm_component_utils(vs_compare_scoreboard)

    function new(string name = "vs_compare_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        buffer_export = new("buffer_export", this);
        fifo_export = new("fifo_export", this);
        buffer_display_delay_min = 32'hFFFF_FFFF;
        fifo_display_delay_min = 32'hFFFF_FFFF;
        buffer_first_tear_y_min = 32'hFFFF_FFFF;
        fifo_first_tear_y_min = 32'hFFFF_FFFF;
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

    function automatic bit pixel_matches_frame(
        input int unsigned frame_id,
        input int signed cam_x,
        input int signed cam_y,
        input logic [11:0] pixel
    );
        int unsigned addr;

        if (cam_x < 0) return 0;
        if (cam_y < 0) return 0;
        if (cam_x >= FRAME_WIDTH) return 0;
        if (cam_y >= FRAME_HEIGHT) return 0;

        addr = (cam_y * FRAME_WIDTH) + cam_x;
        return (pixel === expected_rgb444(frame_id, addr));
    endfunction

    function automatic int signed infer_display_frame(
        input logic [11:0] pixel,
        input int unsigned vga_x,
        input int unsigned vga_y
    );
        int signed cam_x;
        int signed cam_y;
        int signed match_id;
        int unsigned match_count;
        bit fid_match;

        cam_x = vga_x >> 1;
        cam_y = vga_y >> 1;
        match_id = -1;
        match_count = 0;

        for (int unsigned fid = 0; fid < MAX_TRACK_FRAMES; fid++) begin
            fid_match = 0;

            // Small horizontal tolerance handles 1-3 cycle framebuffer read/display latency.
            for (int signed dx = -3; dx <= 3; dx++) begin
                if (pixel_matches_frame(fid, cam_x + dx, cam_y, pixel)) begin
                    fid_match = 1;
                end
            end

            if (fid_match) begin
                match_id = fid;
                match_count++;
            end
        end

        if (match_count == 1) return match_id;
        else return -1;
    endfunction

    function void maybe_record_buffer_delay(input int unsigned frame_id, input int unsigned display_cycle);
        int unsigned delay;

        if (!buffer_frame_complete_seen.exists(frame_id)) return;
        if (!buffer_frame_complete_seen[frame_id]) return;
        if (buffer_delay_seen.exists(frame_id) && buffer_delay_seen[frame_id]) return;

        delay = (display_cycle >= buffer_frame_complete_cycle[frame_id]) ?
                (display_cycle - buffer_frame_complete_cycle[frame_id]) : 0;

        if (delay < buffer_display_delay_min) buffer_display_delay_min = delay;
        if (delay > buffer_display_delay_max) buffer_display_delay_max = delay;
        buffer_display_delay_sum += delay;
        buffer_display_delay_count++;
        buffer_delay_seen[frame_id] = 1;
    endfunction

    function void maybe_record_fifo_delay(input int unsigned frame_id, input int unsigned display_cycle);
        int unsigned delay;

        if (!fifo_frame_complete_seen.exists(frame_id)) return;
        if (!fifo_frame_complete_seen[frame_id]) return;
        if (fifo_delay_seen.exists(frame_id) && fifo_delay_seen[frame_id]) return;

        delay = (display_cycle >= fifo_frame_complete_cycle[frame_id]) ?
                (display_cycle - fifo_frame_complete_cycle[frame_id]) : 0;

        if (delay < fifo_display_delay_min) fifo_display_delay_min = delay;
        if (delay > fifo_display_delay_max) fifo_display_delay_max = delay;
        fifo_display_delay_sum += delay;
        fifo_display_delay_count++;
        fifo_delay_seen[frame_id] = 1;
    endfunction

    function void process_buffer_write(vs_obs_item obs);
        buffer_writes += obs.wr_en;
        buffer_bad += obs.frame_bad || obs.line_error;
        buffer_overflow += obs.fifo_overflow;
        buffer_underflow += obs.fifo_underflow || obs.underflow_event;
        buffer_drop += obs.drop_frame;
        buffer_skip += obs.skip_pixel;

        if (obs.wr_en) begin
            if (obs.wr_addr < FRAME_PIXELS) begin
                buffer_frame_write_count[obs.frame_id]++;

                if (obs.wr_data !== expected_rgb444(obs.frame_id, obs.wr_addr)) begin
                    buffer_mismatch++;
                end

                if ((buffer_frame_write_count[obs.frame_id] == FRAME_PIXELS) &&
                    (!buffer_frame_complete_seen.exists(obs.frame_id) || !buffer_frame_complete_seen[obs.frame_id])) begin
                    buffer_frame_complete_seen[obs.frame_id] = 1;
                    buffer_frame_complete_cycle[obs.frame_id] = obs.cycle_count;
                    buffer_completed_frames++;

                    if (buffer_first_display_cycle.exists(obs.frame_id)) begin
                        maybe_record_buffer_delay(obs.frame_id, buffer_first_display_cycle[obs.frame_id]);
                    end
                end
            end else begin
                buffer_mismatch++;
            end
        end
    endfunction

    function void process_fifo_write(vs_obs_item obs);
        fifo_writes += obs.wr_en;
        fifo_bad += obs.frame_bad || obs.line_error;
        fifo_overflow += obs.fifo_overflow;
        fifo_underflow += obs.fifo_underflow || obs.underflow_event;
        fifo_drop += obs.drop_frame;
        fifo_skip += obs.skip_pixel;

        if (obs.wr_en) begin
            if (obs.wr_addr < FRAME_PIXELS) begin
                fifo_frame_write_count[obs.frame_id]++;

                if (obs.wr_data !== expected_rgb444(obs.frame_id, obs.wr_addr)) begin
                    fifo_mismatch++;
                end

                if ((fifo_frame_write_count[obs.frame_id] == FRAME_PIXELS) &&
                    (!fifo_frame_complete_seen.exists(obs.frame_id) || !fifo_frame_complete_seen[obs.frame_id])) begin
                    fifo_frame_complete_seen[obs.frame_id] = 1;
                    fifo_frame_complete_cycle[obs.frame_id] = obs.cycle_count;
                    fifo_completed_frames++;

                    if (fifo_first_display_cycle.exists(obs.frame_id)) begin
                        maybe_record_fifo_delay(obs.frame_id, fifo_first_display_cycle[obs.frame_id]);
                    end
                end
            end else begin
                fifo_mismatch++;
            end
        end
    endfunction

    function void start_buffer_vga_frame(input int unsigned cycle_count);
        finalize_buffer_vga_frame();

        if (buffer_vga_analyzed >= TARGET_ANALYZED_VGA_FRAMES) return;

        buffer_vga_started = 1;
        buffer_vga_total++;
        buffer_cur_start_cycle = cycle_count;
        buffer_cur_samples = 0;
        buffer_cur_unknown = 0;
        buffer_cur_row_switches = 0;
        buffer_cur_first_tear_y = 0;
        buffer_cur_has_valid = 0;
        buffer_cur_last_frame_id = 0;
        buffer_cur_last_y = 0;
        buffer_cur_count.delete();
    endfunction

    function void start_fifo_vga_frame(input int unsigned cycle_count);
        finalize_fifo_vga_frame();

        if (fifo_vga_analyzed >= TARGET_ANALYZED_VGA_FRAMES) return;

        fifo_vga_started = 1;
        fifo_vga_total++;
        fifo_cur_start_cycle = cycle_count;
        fifo_cur_samples = 0;
        fifo_cur_unknown = 0;
        fifo_cur_row_switches = 0;
        fifo_cur_first_tear_y = 0;
        fifo_cur_has_valid = 0;
        fifo_cur_last_frame_id = 0;
        fifo_cur_last_y = 0;
        fifo_cur_count.delete();
    endfunction

    function void sample_buffer_vga(vs_obs_item obs);
        int signed frame_guess;

        if (!buffer_vga_started) return;

        buffer_cur_samples++;
        frame_guess = infer_display_frame(obs.vga_pixel, obs.x, obs.y);

        if (frame_guess < 0) begin
            buffer_cur_unknown++;
            return;
        end

        buffer_cur_count[frame_guess]++;

        if (!buffer_cur_has_valid) begin
            buffer_cur_has_valid = 1;
            buffer_cur_last_frame_id = frame_guess;
            buffer_cur_last_y = obs.y;
        end else begin
            if ((obs.y != buffer_cur_last_y) && (frame_guess != buffer_cur_last_frame_id)) begin
                buffer_cur_row_switches++;
                if (buffer_cur_row_switches == 1) buffer_cur_first_tear_y = obs.y;
            end

            buffer_cur_last_frame_id = frame_guess;
            buffer_cur_last_y = obs.y;
        end
    endfunction

    function void sample_fifo_vga(vs_obs_item obs);
        int signed frame_guess;

        if (!fifo_vga_started) return;

        fifo_cur_samples++;
        frame_guess = infer_display_frame(obs.vga_pixel, obs.x, obs.y);

        if (frame_guess < 0) begin
            fifo_cur_unknown++;
            return;
        end

        fifo_cur_count[frame_guess]++;

        if (!fifo_cur_has_valid) begin
            fifo_cur_has_valid = 1;
            fifo_cur_last_frame_id = frame_guess;
            fifo_cur_last_y = obs.y;
        end else begin
            if ((obs.y != fifo_cur_last_y) && (frame_guess != fifo_cur_last_frame_id)) begin
                fifo_cur_row_switches++;
                if (fifo_cur_row_switches == 1) fifo_cur_first_tear_y = obs.y;
            end

            fifo_cur_last_frame_id = frame_guess;
            fifo_cur_last_y = obs.y;
        end
    endfunction

    function void finalize_buffer_vga_frame();
        int unsigned dominant_id;
        int unsigned dominant_count;
        int unsigned second_count;
        bit is_torn;
        bit is_corrupt;

        if (!buffer_vga_started) return;
        if (buffer_vga_analyzed >= TARGET_ANALYZED_VGA_FRAMES) begin
            buffer_vga_started = 0;
            return;
        end
        if (buffer_cur_samples < MIN_DISPLAY_SAMPLES) return;

        dominant_id = 0;
        dominant_count = 0;
        second_count = 0;

        foreach (buffer_cur_count[fid]) begin
            if (buffer_cur_count[fid] > dominant_count) begin
                second_count = dominant_count;
                dominant_count = buffer_cur_count[fid];
                dominant_id = fid;
            end else if (buffer_cur_count[fid] > second_count) begin
                second_count = buffer_cur_count[fid];
            end
        end

        buffer_vga_analyzed++;
        is_corrupt = (dominant_count == 0) || (buffer_cur_unknown > ((buffer_cur_samples * 3) / 4));
        is_torn = !is_corrupt && ((second_count >= TEAR_SECONDARY_SAMPLE_MIN) || (buffer_cur_row_switches > 0));

        if (is_corrupt) begin
            buffer_vga_corrupt++;
        end else if (is_torn) begin
            buffer_vga_torn++;

            if (buffer_cur_first_tear_y >= 480) buffer_cur_first_tear_y = 479;

            buffer_torn_affected_lines_sum += (480 - buffer_cur_first_tear_y);
            buffer_first_tear_y_sum += buffer_cur_first_tear_y;
            buffer_row_switch_sum += buffer_cur_row_switches;

            if (buffer_cur_first_tear_y < buffer_first_tear_y_min) buffer_first_tear_y_min = buffer_cur_first_tear_y;
            if (buffer_cur_first_tear_y > buffer_first_tear_y_max) buffer_first_tear_y_max = buffer_cur_first_tear_y;

            `uvm_info(get_type_name(),
                $sformatf("BUFFER display tear: vga_frame=%0d dominant_frame=%0d secondary_samples=%0d row_switches=%0d first_tear_y=%0d severity=%.2f%% unknown=%0d/%0d",
                buffer_vga_total, dominant_id, second_count, buffer_cur_row_switches, buffer_cur_first_tear_y,
                (100.0 * $itor(480 - buffer_cur_first_tear_y)) / 480.0,
                buffer_cur_unknown, buffer_cur_samples), UVM_LOW)
        end else begin
            buffer_vga_clean++;
        end

        if (!is_corrupt) begin
            if (buffer_have_last_display && (dominant_id == buffer_last_display_frame_id)) begin
                buffer_vga_repeated++;
            end

            buffer_have_last_display = 1;
            buffer_last_display_frame_id = dominant_id;

            if (!buffer_displayed_once.exists(dominant_id) || !buffer_displayed_once[dominant_id]) begin
                buffer_displayed_once[dominant_id] = 1;
                buffer_first_display_cycle[dominant_id] = buffer_cur_start_cycle;
                maybe_record_buffer_delay(dominant_id, buffer_cur_start_cycle);
            end
        end

        buffer_vga_started = 0;
    endfunction

    function void finalize_fifo_vga_frame();
        int unsigned dominant_id;
        int unsigned dominant_count;
        int unsigned second_count;
        bit is_torn;
        bit is_corrupt;

        if (!fifo_vga_started) return;
        if (fifo_vga_analyzed >= TARGET_ANALYZED_VGA_FRAMES) begin
            fifo_vga_started = 0;
            return;
        end
        if (fifo_cur_samples < MIN_DISPLAY_SAMPLES) return;

        dominant_id = 0;
        dominant_count = 0;
        second_count = 0;

        foreach (fifo_cur_count[fid]) begin
            if (fifo_cur_count[fid] > dominant_count) begin
                second_count = dominant_count;
                dominant_count = fifo_cur_count[fid];
                dominant_id = fid;
            end else if (fifo_cur_count[fid] > second_count) begin
                second_count = fifo_cur_count[fid];
            end
        end

        fifo_vga_analyzed++;
        is_corrupt = (dominant_count == 0) || (fifo_cur_unknown > ((fifo_cur_samples * 3) / 4));
        is_torn = !is_corrupt && ((second_count >= TEAR_SECONDARY_SAMPLE_MIN) || (fifo_cur_row_switches > 0));

        if (is_corrupt) begin
            fifo_vga_corrupt++;
        end else if (is_torn) begin
            fifo_vga_torn++;

            if (fifo_cur_first_tear_y >= 480) fifo_cur_first_tear_y = 479;

            fifo_torn_affected_lines_sum += (480 - fifo_cur_first_tear_y);
            fifo_first_tear_y_sum += fifo_cur_first_tear_y;
            fifo_row_switch_sum += fifo_cur_row_switches;

            if (fifo_cur_first_tear_y < fifo_first_tear_y_min) fifo_first_tear_y_min = fifo_cur_first_tear_y;
            if (fifo_cur_first_tear_y > fifo_first_tear_y_max) fifo_first_tear_y_max = fifo_cur_first_tear_y;

            `uvm_info(get_type_name(),
                $sformatf("FIFO display tear: vga_frame=%0d dominant_frame=%0d secondary_samples=%0d row_switches=%0d first_tear_y=%0d severity=%.2f%% unknown=%0d/%0d",
                fifo_vga_total, dominant_id, second_count, fifo_cur_row_switches, fifo_cur_first_tear_y,
                (100.0 * $itor(480 - fifo_cur_first_tear_y)) / 480.0,
                fifo_cur_unknown, fifo_cur_samples), UVM_LOW)
        end else begin
            fifo_vga_clean++;
        end

        if (!is_corrupt) begin
            if (fifo_have_last_display && (dominant_id == fifo_last_display_frame_id)) begin
                fifo_vga_repeated++;
            end

            fifo_have_last_display = 1;
            fifo_last_display_frame_id = dominant_id;

            if (!fifo_displayed_once.exists(dominant_id) || !fifo_displayed_once[dominant_id]) begin
                fifo_displayed_once[dominant_id] = 1;
                fifo_first_display_cycle[dominant_id] = fifo_cur_start_cycle;
                maybe_record_fifo_delay(dominant_id, fifo_cur_start_cycle);
            end
        end

        fifo_vga_started = 0;
    endfunction

    function int unsigned count_buffer_displayed_frames();
        int unsigned count;
        count = 0;
        foreach (buffer_displayed_once[fid]) begin
            if (buffer_displayed_once[fid]) count++;
        end
        return count;
    endfunction

    function int unsigned count_fifo_displayed_frames();
        int unsigned count;
        count = 0;
        foreach (fifo_displayed_once[fid]) begin
            if (fifo_displayed_once[fid]) count++;
        end
        return count;
    endfunction

    function real percent(input int unsigned part, input int unsigned total);
        if (total == 0) return 0.0;
        return (100.0 * part) / total;
    endfunction

    function real avg_delay(input longint unsigned sum, input int unsigned count);
        if (count == 0) return 0.0;
        return $itor(sum) / $itor(count);
    endfunction

    function real avg_torn_severity(input longint unsigned affected_lines_sum, input int unsigned torn_count);
        if (torn_count == 0) return 0.0;
        return (100.0 * $itor(affected_lines_sum)) / (480.0 * $itor(torn_count));
    endfunction

    function real overall_severity(input longint unsigned affected_lines_sum, input int unsigned analyzed_count);
        if (analyzed_count == 0) return 0.0;
        return (100.0 * $itor(affected_lines_sum)) / (480.0 * $itor(analyzed_count));
    endfunction

    function real avg_first_tear_y(input longint unsigned first_y_sum, input int unsigned torn_count);
        if (torn_count == 0) return 0.0;
        return $itor(first_y_sum) / $itor(torn_count);
    endfunction

    function real avg_row_switches(input longint unsigned row_switch_sum, input int unsigned torn_count);
        if (torn_count == 0) return 0.0;
        return $itor(row_switch_sum) / $itor(torn_count);
    endfunction

    function real reduction_percent(input real baseline, input real improved);
        if (baseline <= 0.0) return 0.0;
        return (100.0 * (baseline - improved)) / baseline;
    endfunction

    function void write_buffer(vs_obs_item obs);
        process_buffer_write(obs);

        if (obs.vga_frame_start) begin
            start_buffer_vga_frame(obs.cycle_count);
        end

        if (obs.vga_sample) begin
            sample_buffer_vga(obs);
        end
    endfunction

    function void write_fifo(vs_obs_item obs);
        process_fifo_write(obs);

        if (obs.vga_frame_start) begin
            start_fifo_vga_frame(obs.cycle_count);
        end

        if (obs.vga_sample) begin
            sample_fifo_vga(obs);
        end
    endfunction

    function void report_phase(uvm_phase phase);
        int unsigned buffer_displayed;
        int unsigned fifo_displayed;
        int unsigned buffer_dropped_est;
        int unsigned fifo_dropped_est;
        real buffer_avg_delay;
        real fifo_avg_delay;
        real fifo_extra_delay;
        real buffer_avg_torn_severity;
        real fifo_avg_torn_severity;
        real buffer_overall_severity;
        real fifo_overall_severity;
        real severity_reduction;
        real tear_ratio_reduction;

        super.report_phase(phase);

        finalize_buffer_vga_frame();
        finalize_fifo_vga_frame();

        buffer_displayed = count_buffer_displayed_frames();
        fifo_displayed = count_fifo_displayed_frames();

        buffer_dropped_est = (buffer_completed_frames > buffer_displayed) ? (buffer_completed_frames - buffer_displayed) : 0;
        fifo_dropped_est = (fifo_completed_frames > fifo_displayed) ? (fifo_completed_frames - fifo_displayed) : 0;

        buffer_avg_delay = avg_delay(buffer_display_delay_sum, buffer_display_delay_count);
        fifo_avg_delay = avg_delay(fifo_display_delay_sum, fifo_display_delay_count);
        fifo_extra_delay = fifo_avg_delay - buffer_avg_delay;

        buffer_avg_torn_severity = avg_torn_severity(buffer_torn_affected_lines_sum, buffer_vga_torn);
        fifo_avg_torn_severity = avg_torn_severity(fifo_torn_affected_lines_sum, fifo_vga_torn);
        buffer_overall_severity = overall_severity(buffer_torn_affected_lines_sum, buffer_vga_analyzed);
        fifo_overall_severity = overall_severity(fifo_torn_affected_lines_sum, fifo_vga_analyzed);
        severity_reduction = reduction_percent(buffer_overall_severity, fifo_overall_severity);
        tear_ratio_reduction = reduction_percent(percent(buffer_vga_torn, buffer_vga_analyzed), percent(fifo_vga_torn, fifo_vga_analyzed));

        `uvm_info(get_type_name(), "ARCHITECTURE COMPARISON SUMMARY", UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("target analyzed VGA frames per DUT=%0d", TARGET_ANALYZED_VGA_FRAMES), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("storage sanity: buffer_writes=%0d fifo_writes=%0d buffer_completed_frames=%0d fifo_completed_frames=%0d",
            buffer_writes, fifo_writes, buffer_completed_frames, fifo_completed_frames), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("storage mismatch sanity: buffer_mismatch=%0d fifo_mismatch=%0d",
            buffer_mismatch, fifo_mismatch), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("display frames: buffer_total=%0d buffer_analyzed=%0d | fifo_total=%0d fifo_analyzed=%0d",
            buffer_vga_total, buffer_vga_analyzed, fifo_vga_total, fifo_vga_analyzed), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("tear ratio: buffer=%0d/%0d (%.2f%%) fifo=%0d/%0d (%.2f%%) reduction=%.2f%%",
            buffer_vga_torn, buffer_vga_analyzed, percent(buffer_vga_torn, buffer_vga_analyzed),
            fifo_vga_torn, fifo_vga_analyzed, percent(fifo_vga_torn, fifo_vga_analyzed), tear_ratio_reduction), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("tear severity overall: buffer=%.2f%% fifo=%.2f%% reduction=%.2f%%",
            buffer_overall_severity, fifo_overall_severity, severity_reduction), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("tear severity when torn: buffer_avg=%.2f%% fifo_avg=%.2f%%",
            buffer_avg_torn_severity, fifo_avg_torn_severity), UVM_NONE)

        if (buffer_vga_torn > 0) begin
            `uvm_info(get_type_name(),
                $sformatf("buffer tear location: avg_first_y=%.2f min_first_y=%0d max_first_y=%0d avg_row_switches=%.2f",
                avg_first_tear_y(buffer_first_tear_y_sum, buffer_vga_torn),
                buffer_first_tear_y_min, buffer_first_tear_y_max,
                avg_row_switches(buffer_row_switch_sum, buffer_vga_torn)), UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), "buffer tear location: N/A", UVM_NONE)
        end

        if (fifo_vga_torn > 0) begin
            `uvm_info(get_type_name(),
                $sformatf("fifo tear location: avg_first_y=%.2f min_first_y=%0d max_first_y=%0d avg_row_switches=%.2f",
                avg_first_tear_y(fifo_first_tear_y_sum, fifo_vga_torn),
                fifo_first_tear_y_min, fifo_first_tear_y_max,
                avg_row_switches(fifo_row_switch_sum, fifo_vga_torn)), UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), "fifo tear location: N/A", UVM_NONE)
        end

        `uvm_info(get_type_name(),
            $sformatf("frame stability: buffer_clean=%0d corrupt=%0d repeated=%0d stable_ratio=%.2f%% | fifo_clean=%0d corrupt=%0d repeated=%0d stable_ratio=%.2f%%",
            buffer_vga_clean, buffer_vga_corrupt, buffer_vga_repeated, percent(buffer_vga_clean, buffer_vga_analyzed),
            fifo_vga_clean, fifo_vga_corrupt, fifo_vga_repeated, percent(fifo_vga_clean, fifo_vga_analyzed)), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("displayed/dropped estimate: buffer_displayed_unique=%0d buffer_dropped_est=%0d fifo_displayed_unique=%0d fifo_dropped_est=%0d",
            buffer_displayed, buffer_dropped_est, fifo_displayed, fifo_dropped_est), UVM_NONE)

        if (buffer_display_delay_count > 0) begin
            `uvm_info(get_type_name(),
                $sformatf("buffer display delay cycles: min=%0d max=%0d avg=%.2f count=%0d",
                buffer_display_delay_min, buffer_display_delay_max, buffer_avg_delay, buffer_display_delay_count), UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), "buffer display delay cycles: N/A", UVM_NONE)
        end

        if (fifo_display_delay_count > 0) begin
            `uvm_info(get_type_name(),
                $sformatf("fifo display delay cycles: min=%0d max=%0d avg=%.2f count=%0d",
                fifo_display_delay_min, fifo_display_delay_max, fifo_avg_delay, fifo_display_delay_count), UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), "fifo display delay cycles: N/A", UVM_NONE)
        end

        if ((buffer_display_delay_count > 0) && (fifo_display_delay_count > 0)) begin
            `uvm_info(get_type_name(),
                $sformatf("fifo extra display delay avg cycles=%.2f", fifo_extra_delay), UVM_NONE)
        end else begin
            `uvm_info(get_type_name(), "fifo extra display delay avg cycles=N/A", UVM_NONE)
        end

        `uvm_info(get_type_name(),
            $sformatf("bad/recovery events: buffer_bad=%0d fifo_bad=%0d buffer_drop=%0d fifo_drop=%0d buffer_skip=%0d fifo_skip=%0d",
            buffer_bad, fifo_bad, buffer_drop, fifo_drop, buffer_skip, fifo_skip), UVM_NONE)

        `uvm_info(get_type_name(),
            $sformatf("overflow/underflow: buffer_overflow=%0d fifo_overflow=%0d buffer_underflow=%0d fifo_underflow=%0d",
            buffer_overflow, fifo_overflow, buffer_underflow, fifo_underflow), UVM_NONE)

        if ((buffer_vga_analyzed < TARGET_ANALYZED_VGA_FRAMES) || (fifo_vga_analyzed < TARGET_ANALYZED_VGA_FRAMES)) begin
            `uvm_warning(get_type_name(),
                $sformatf("Fewer than target VGA frames analyzed: buffer=%0d fifo=%0d target=%0d. Increase post_wait_cycles if needed.",
                buffer_vga_analyzed, fifo_vga_analyzed, TARGET_ANALYZED_VGA_FRAMES))
        end

        if ((buffer_mismatch == 0) && (fifo_mismatch == 0) &&
            (buffer_vga_analyzed > 0) && (fifo_vga_analyzed > 0)) begin
            `uvm_info(get_type_name(), "Architecture display-metric comparison COMPLETED", UVM_NONE)
        end else begin
            `uvm_warning(get_type_name(), "Architecture comparison completed, but some metrics are invalid or storage sanity failed")
        end
    endfunction

endclass
