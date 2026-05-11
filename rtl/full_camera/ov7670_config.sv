`timescale 1ns / 1ps

module ov7670_config(
    input logic clk,
    input logic rst_n,
    input logic start,
    input logic sccb_busy,
    input logic sccb_done,
    input logic sccb_error,

    output logic sccb_start,
    output logic [7:0] reg_addr,
    output logic [7:0] reg_data,
    output logic busy,
    output logic done,
    output logic error
);

localparam int CONFIG_LEN = 165;
localparam int INTER_WRITE_DELAY_CYCLES = 250_000; // 10 ms delay after each write at 25 MHz

logic [7:0] config_index;
logic [17:0] inter_write_count;

typedef enum logic [2:0] {
    IDLE,
    SEND,
    PENDING,
    WAIT_BETWEEN,
    NEXT,
    CFG_DONE
} status_t;

status_t config_state;

always_comb begin
    case (config_index)
        8'd  0: begin reg_addr = 8'h12; reg_data = 8'h14; end 
        8'd  1: begin reg_addr = 8'h40; reg_data = 8'hd0; end 
        8'd  2: begin reg_addr = 8'h3a; reg_data = 8'h04; end
        8'd  3: begin reg_addr = 8'h3d; reg_data = 8'hc8; end
        8'd  4: begin reg_addr = 8'h1e; reg_data = 8'h31; end
        8'd  5: begin reg_addr = 8'h6b; reg_data = 8'h00; end
        8'd  6: begin reg_addr = 8'h32; reg_data = 8'hb6; end
        8'd  7: begin reg_addr = 8'h17; reg_data = 8'h13; end
        8'd  8: begin reg_addr = 8'h18; reg_data = 8'h01; end
        8'd  9: begin reg_addr = 8'h19; reg_data = 8'h02; end
        8'd 10: begin reg_addr = 8'h1a; reg_data = 8'h7a; end
        8'd 11: begin reg_addr = 8'h03; reg_data = 8'h0a; end
        8'd 12: begin reg_addr = 8'h0c; reg_data = 8'h00; end
        8'd 13: begin reg_addr = 8'h3e; reg_data = 8'h00; end
        8'd 14: begin reg_addr = 8'h70; reg_data = 8'h00; end
        8'd 15: begin reg_addr = 8'h71; reg_data = 8'h00; end
        8'd 16: begin reg_addr = 8'h72; reg_data = 8'h11; end
        8'd 17: begin reg_addr = 8'h73; reg_data = 8'h00; end
        8'd 18: begin reg_addr = 8'ha2; reg_data = 8'h02; end
        8'd 19: begin reg_addr = 8'h11; reg_data = 8'h80; end
        8'd 20: begin reg_addr = 8'h7a; reg_data = 8'h20; end
        8'd 21: begin reg_addr = 8'h7b; reg_data = 8'h1c; end
        8'd 22: begin reg_addr = 8'h7c; reg_data = 8'h28; end
        8'd 23: begin reg_addr = 8'h7d; reg_data = 8'h3c; end
        8'd 24: begin reg_addr = 8'h7e; reg_data = 8'h55; end
        8'd 25: begin reg_addr = 8'h7f; reg_data = 8'h68; end
        8'd 26: begin reg_addr = 8'h80; reg_data = 8'h76; end
        8'd 27: begin reg_addr = 8'h81; reg_data = 8'h80; end
        8'd 28: begin reg_addr = 8'h82; reg_data = 8'h88; end
        8'd 29: begin reg_addr = 8'h83; reg_data = 8'h8f; end
        8'd 30: begin reg_addr = 8'h84; reg_data = 8'h96; end
        8'd 31: begin reg_addr = 8'h85; reg_data = 8'ha3; end
        8'd 32: begin reg_addr = 8'h86; reg_data = 8'haf; end
        8'd 33: begin reg_addr = 8'h87; reg_data = 8'hc4; end
        8'd 34: begin reg_addr = 8'h88; reg_data = 8'hd7; end
        8'd 35: begin reg_addr = 8'h89; reg_data = 8'he8; end
        8'd 36: begin reg_addr = 8'h13; reg_data = 8'he0; end
        8'd 37: begin reg_addr = 8'h00; reg_data = 8'h00; end
        8'd 38: begin reg_addr = 8'h10; reg_data = 8'h00; end
        8'd 39: begin reg_addr = 8'h0d; reg_data = 8'h00; end
        8'd 40: begin reg_addr = 8'h14; reg_data = 8'h28; end
        8'd 41: begin reg_addr = 8'ha5; reg_data = 8'h05; end
        8'd 42: begin reg_addr = 8'hab; reg_data = 8'h07; end
        8'd 43: begin reg_addr = 8'h24; reg_data = 8'h75; end
        8'd 44: begin reg_addr = 8'h25; reg_data = 8'h63; end
        8'd 45: begin reg_addr = 8'h26; reg_data = 8'ha5; end
        8'd 46: begin reg_addr = 8'h9f; reg_data = 8'h78; end
        8'd 47: begin reg_addr = 8'ha0; reg_data = 8'h68; end
        8'd 48: begin reg_addr = 8'ha1; reg_data = 8'h03; end
        8'd 49: begin reg_addr = 8'ha6; reg_data = 8'hdf; end
        8'd 50: begin reg_addr = 8'ha7; reg_data = 8'hdf; end
        8'd 51: begin reg_addr = 8'ha8; reg_data = 8'hf0; end
        8'd 52: begin reg_addr = 8'ha9; reg_data = 8'h90; end
        8'd 53: begin reg_addr = 8'haa; reg_data = 8'h94; end
        8'd 54: begin reg_addr = 8'h13; reg_data = 8'hef; end
        8'd 55: begin reg_addr = 8'h0e; reg_data = 8'h61; end
        8'd 56: begin reg_addr = 8'h0f; reg_data = 8'h4b; end
        8'd 57: begin reg_addr = 8'h16; reg_data = 8'h02; end
        8'd 58: begin reg_addr = 8'h21; reg_data = 8'h02; end
        8'd 59: begin reg_addr = 8'h22; reg_data = 8'h91; end
        8'd 60: begin reg_addr = 8'h29; reg_data = 8'h07; end
        8'd 61: begin reg_addr = 8'h33; reg_data = 8'h0b; end
        8'd 62: begin reg_addr = 8'h35; reg_data = 8'h0b; end
        8'd 63: begin reg_addr = 8'h37; reg_data = 8'h1d; end
        8'd 64: begin reg_addr = 8'h38; reg_data = 8'h71; end
        8'd 65: begin reg_addr = 8'h39; reg_data = 8'h2a; end
        8'd 66: begin reg_addr = 8'h3c; reg_data = 8'h78; end
        8'd 67: begin reg_addr = 8'h4d; reg_data = 8'h40; end
        8'd 68: begin reg_addr = 8'h4e; reg_data = 8'h20; end
        8'd 69: begin reg_addr = 8'h69; reg_data = 8'h00; end
        8'd 70: begin reg_addr = 8'h74; reg_data = 8'h19; end
        8'd 71: begin reg_addr = 8'h8d; reg_data = 8'h4f; end
        8'd 72: begin reg_addr = 8'h8e; reg_data = 8'h00; end
        8'd 73: begin reg_addr = 8'h8f; reg_data = 8'h00; end
        8'd 74: begin reg_addr = 8'h90; reg_data = 8'h00; end
        8'd 75: begin reg_addr = 8'h91; reg_data = 8'h00; end
        8'd 76: begin reg_addr = 8'h92; reg_data = 8'h00; end
        8'd 77: begin reg_addr = 8'h96; reg_data = 8'h00; end
        8'd 78: begin reg_addr = 8'h9a; reg_data = 8'h80; end
        8'd 79: begin reg_addr = 8'hb0; reg_data = 8'h84; end
        8'd 80: begin reg_addr = 8'hb1; reg_data = 8'h0c; end
        8'd 81: begin reg_addr = 8'hb2; reg_data = 8'h0e; end
        8'd 82: begin reg_addr = 8'hb3; reg_data = 8'h82; end
        8'd 83: begin reg_addr = 8'hb8; reg_data = 8'h0a; end
        8'd 84: begin reg_addr = 8'h43; reg_data = 8'h14; end
        8'd 85: begin reg_addr = 8'h44; reg_data = 8'hf0; end
        8'd 86: begin reg_addr = 8'h45; reg_data = 8'h34; end
        8'd 87: begin reg_addr = 8'h46; reg_data = 8'h58; end
        8'd 88: begin reg_addr = 8'h47; reg_data = 8'h28; end
        8'd 89: begin reg_addr = 8'h48; reg_data = 8'h3a; end
        8'd 90: begin reg_addr = 8'h59; reg_data = 8'h88; end
        8'd 91: begin reg_addr = 8'h5a; reg_data = 8'h88; end
        8'd 92: begin reg_addr = 8'h5b; reg_data = 8'h44; end
        8'd 93: begin reg_addr = 8'h5c; reg_data = 8'h67; end
        8'd 94: begin reg_addr = 8'h5d; reg_data = 8'h49; end
        8'd 95: begin reg_addr = 8'h5e; reg_data = 8'h0e; end
        8'd 96: begin reg_addr = 8'h64; reg_data = 8'h04; end
        8'd 97: begin reg_addr = 8'h65; reg_data = 8'h20; end
        8'd 98: begin reg_addr = 8'h66; reg_data = 8'h05; end
        8'd 99: begin reg_addr = 8'h94; reg_data = 8'h04; end
        8'd100: begin reg_addr = 8'h95; reg_data = 8'h08; end
        8'd101: begin reg_addr = 8'h6c; reg_data = 8'h0a; end
        8'd102: begin reg_addr = 8'h6d; reg_data = 8'h55; end
        8'd103: begin reg_addr = 8'h6e; reg_data = 8'h11; end
        8'd104: begin reg_addr = 8'h6f; reg_data = 8'h9f; end
        8'd105: begin reg_addr = 8'h6a; reg_data = 8'h40; end
        8'd106: begin reg_addr = 8'h01; reg_data = 8'h40; end
        8'd107: begin reg_addr = 8'h02; reg_data = 8'h40; end
        8'd108: begin reg_addr = 8'h13; reg_data = 8'he7; end
        8'd109: begin reg_addr = 8'h15; reg_data = 8'h00; end
        8'd110: begin reg_addr = 8'h4f; reg_data = 8'h80; end
        8'd111: begin reg_addr = 8'h50; reg_data = 8'h80; end
        8'd112: begin reg_addr = 8'h51; reg_data = 8'h00; end
        8'd113: begin reg_addr = 8'h52; reg_data = 8'h22; end
        8'd114: begin reg_addr = 8'h53; reg_data = 8'h5e; end
        8'd115: begin reg_addr = 8'h54; reg_data = 8'h80; end
        8'd116: begin reg_addr = 8'h58; reg_data = 8'h9e; end
        8'd117: begin reg_addr = 8'h41; reg_data = 8'h08; end
        8'd118: begin reg_addr = 8'h3f; reg_data = 8'h00; end
        8'd119: begin reg_addr = 8'h75; reg_data = 8'h05; end
        8'd120: begin reg_addr = 8'h76; reg_data = 8'he1; end
        8'd121: begin reg_addr = 8'h4c; reg_data = 8'h00; end
        8'd122: begin reg_addr = 8'h77; reg_data = 8'h01; end
        8'd123: begin reg_addr = 8'h4b; reg_data = 8'h09; end
        8'd124: begin reg_addr = 8'hc9; reg_data = 8'hf0; end
        8'd125: begin reg_addr = 8'h41; reg_data = 8'h38; end
        8'd126: begin reg_addr = 8'h56; reg_data = 8'h40; end
        8'd127: begin reg_addr = 8'h34; reg_data = 8'h11; end
        8'd128: begin reg_addr = 8'h3b; reg_data = 8'h02; end
        8'd129: begin reg_addr = 8'ha4; reg_data = 8'h89; end
        8'd130: begin reg_addr = 8'h96; reg_data = 8'h00; end
        8'd131: begin reg_addr = 8'h97; reg_data = 8'h30; end
        8'd132: begin reg_addr = 8'h98; reg_data = 8'h20; end
        8'd133: begin reg_addr = 8'h99; reg_data = 8'h30; end
        8'd134: begin reg_addr = 8'h9a; reg_data = 8'h84; end
        8'd135: begin reg_addr = 8'h9b; reg_data = 8'h29; end
        8'd136: begin reg_addr = 8'h9c; reg_data = 8'h03; end
        8'd137: begin reg_addr = 8'h9d; reg_data = 8'h4c; end
        8'd138: begin reg_addr = 8'h9e; reg_data = 8'h3f; end
        8'd139: begin reg_addr = 8'h78; reg_data = 8'h04; end
        8'd140: begin reg_addr = 8'h79; reg_data = 8'h01; end
        8'd141: begin reg_addr = 8'hc8; reg_data = 8'hf0; end
        8'd142: begin reg_addr = 8'h79; reg_data = 8'h0f; end
        8'd143: begin reg_addr = 8'hc8; reg_data = 8'h00; end
        8'd144: begin reg_addr = 8'h79; reg_data = 8'h10; end
        8'd145: begin reg_addr = 8'hc8; reg_data = 8'h7e; end
        8'd146: begin reg_addr = 8'h79; reg_data = 8'h0a; end
        8'd147: begin reg_addr = 8'hc8; reg_data = 8'h80; end
        8'd148: begin reg_addr = 8'h79; reg_data = 8'h0b; end
        8'd149: begin reg_addr = 8'hc8; reg_data = 8'h01; end
        8'd150: begin reg_addr = 8'h79; reg_data = 8'h0c; end
        8'd151: begin reg_addr = 8'hc8; reg_data = 8'h0f; end
        8'd152: begin reg_addr = 8'h79; reg_data = 8'h0d; end
        8'd153: begin reg_addr = 8'hc8; reg_data = 8'h20; end
        8'd154: begin reg_addr = 8'h79; reg_data = 8'h09; end
        8'd155: begin reg_addr = 8'hc8; reg_data = 8'h80; end
        8'd156: begin reg_addr = 8'h79; reg_data = 8'h02; end
        8'd157: begin reg_addr = 8'hc8; reg_data = 8'hc0; end
        8'd158: begin reg_addr = 8'h79; reg_data = 8'h03; end
        8'd159: begin reg_addr = 8'hc8; reg_data = 8'h40; end
        8'd160: begin reg_addr = 8'h79; reg_data = 8'h05; end
        8'd161: begin reg_addr = 8'hc8; reg_data = 8'h30; end
        8'd162: begin reg_addr = 8'h79; reg_data = 8'h26; end
        8'd163: begin reg_addr = 8'h09; reg_data = 8'h03; end
        8'd164: begin reg_addr = 8'h3b; reg_data = 8'h42; end
        default: begin reg_addr = 8'h00; reg_data = 8'h00; end
    endcase
end

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sccb_start <= 0;
        busy <= 0;
        done <= 0;
        error <= 0;
        config_index <= 0;
        inter_write_count <= 0;
        config_state <= IDLE;

    end else begin
        sccb_start <= 0;
        done <= 0;

        case (config_state)
            IDLE: begin
                busy <= 0;

                if (start) begin
                    busy <= 1;
                    done <= 0;
                    error <= 0;
                    config_index <= 0;
                    inter_write_count <= 0;
                    config_state <= SEND;
                end
            end

            SEND: begin
                if (!sccb_busy) begin
                    sccb_start <= 1;
                    config_state <= PENDING;
                end
            end

            PENDING: begin
                if (sccb_done) begin
                    if (sccb_error) error <= 1;

                    inter_write_count <= 0;
                    config_state <= WAIT_BETWEEN;
                end
            end

            WAIT_BETWEEN: begin
                if (inter_write_count < INTER_WRITE_DELAY_CYCLES - 1) begin
                    inter_write_count <= inter_write_count + 1;
                end else begin
                    inter_write_count <= 0;
                    config_state <= NEXT;
                end
            end

            NEXT: begin
                if (config_index == CONFIG_LEN - 1) begin
                    config_state <= CFG_DONE;
                end else begin
                    config_index <= config_index + 1;
                    config_state <= SEND;
                end
            end

            CFG_DONE: begin
                busy <= 0;
                done <= 1;
                config_state <= IDLE;
            end

            default: config_state <= IDLE;
        endcase
    end
end

endmodule
