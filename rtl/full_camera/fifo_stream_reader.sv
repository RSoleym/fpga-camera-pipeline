`timescale 1ns / 1ps

module fifo_stream_reader(
    input logic clk,
    input logic rst_n,
    input logic fifo_empty,
    input logic fifo_underflow,
    input logic fifo_skip,
    input logic [11:0] fifo_pixel,
    input logic fifo_sof,
    input logic fifo_sol,
    input logic fifo_eol,
    input logic stream_ready,

    output logic rd_en,
    output logic stream_valid,
    output logic stream_skip,
    output logic [11:0] stream_pixel,
    output logic stream_sof,
    output logic stream_sol,
    output logic stream_eol,
    output logic underflow_prevent,
    output logic underflow_event
);

localparam int TOKEN_BITS = 16;
localparam int BUF_DEPTH = 2;

logic [TOKEN_BITS-1:0] token_0;
logic [TOKEN_BITS-1:0] token_1;
logic [1:0] token_count;

logic rd_pending;
logic pop_token;
logic push_token;
logic [1:0] used_after_pop;
logic [TOKEN_BITS-1:0] fifo_token;

assign fifo_token = {fifo_skip, fifo_sof, fifo_sol, fifo_eol, fifo_pixel};

assign stream_valid = (token_count != 0);
assign {stream_skip, stream_sof, stream_sol, stream_eol, stream_pixel} = token_0;

assign pop_token = stream_valid && stream_ready;
assign push_token = rd_pending;
assign used_after_pop = token_count + rd_pending - pop_token;

assign rd_en = !fifo_empty && (used_after_pop < BUF_DEPTH); //This stops fifo from filling frame buffer

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        token_0 <= 0;
        token_1 <= 0;
        token_count <= 0;
        rd_pending <= 0;
        underflow_prevent <= 0;
        underflow_event <= 0;

    end else begin
        underflow_prevent <= 0;
        underflow_event <= 0;
        rd_pending <= rd_en;

        if (stream_ready && (token_count == 0) && !rd_pending && fifo_empty) underflow_prevent <= 1;
        
        if (fifo_underflow) underflow_event <= 1;

        unique case ({pop_token, push_token})
            2'b00: token_count <= token_count;
            2'b01: begin
                if (token_count == 0) begin
                    token_0 <= fifo_token;
                    token_count <= 1;

                end else if (token_count == 1) begin
                    token_1 <= fifo_token;
                    token_count <= 2;
                end
            end

            2'b10: begin
                if (token_count == 2) begin
                    token_0 <= token_1;
                    token_count <= 1;

                end else begin
                    token_count <= 0;
                end
            end

            2'b11: begin
                if (token_count == 0) begin
                    token_0 <= fifo_token;
                    token_count <= 1;

                end else if (token_count == 1) begin
                    token_0 <= fifo_token;
                    token_count <= 1;

                end else begin
                    token_0 <= token_1;
                    token_1 <= fifo_token;
                    token_count <= 2;
                end
            end
        endcase
    end
end

endmodule
