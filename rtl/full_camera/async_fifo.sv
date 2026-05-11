`timescale 1ns / 1ps

module async_fifo #(
    parameter int FLAG_BITS = 4,
    parameter int FIFO_ADDR_BITS = 14, //2^14 = 16384 entries
    parameter int ALMOST_FULL_MARGIN = 1024,
    parameter int ALMOST_EMPTY_MARGIN = 16
)(
    input logic wr_clk,
    input logic wr_rst_n,
    input logic wr_en,
    input logic wr_skip,
    input logic [11:0] wr_pixel,
    input logic wr_sof, //Start Of Frame
    input logic wr_sol, //Start Of Line
    input logic wr_eol, //End Of Line

    output logic full,
    output logic overflow,
    output logic almost_full,
    output logic [FIFO_ADDR_BITS:0] wr_level,

    input logic rd_clk,
    input logic rd_rst_n,
    input logic rd_en,
    
    output logic rd_skip,
    output logic [11:0] rd_pixel,
    output logic rd_sof, //Start Of Frame
    output logic rd_sol, //Start Of Line
    output logic rd_eol, //End Of Line
    output logic empty,
    output logic underflow,
    output logic almost_empty,
    output logic [FIFO_ADDR_BITS:0] rd_level
);

localparam int FIFO_WORD_BITS = 12 + FLAG_BITS;
localparam int FIFO_DEPTH = 1 << FIFO_ADDR_BITS;

logic [FIFO_ADDR_BITS:0] mem_wr_ptr;
logic [FIFO_ADDR_BITS:0] wr_ptr_next;
logic [FIFO_ADDR_BITS:0] wr_ptr_gray;
logic [FIFO_ADDR_BITS:0] wr_ptr_gray_next;

logic [FIFO_ADDR_BITS:0] mem_rd_ptr;
logic [FIFO_ADDR_BITS:0] rd_ptr_next;
logic [FIFO_ADDR_BITS:0] rd_ptr_gray;
logic [FIFO_ADDR_BITS:0] rd_ptr_gray_next;

logic [FIFO_ADDR_BITS:0] rd_ptr_gray_wr_sync_1;
logic [FIFO_ADDR_BITS:0] rd_ptr_gray_wr_sync_2;
logic [FIFO_ADDR_BITS:0] rd_ptr_bin_wr_sync;

logic [FIFO_ADDR_BITS:0] wr_ptr_gray_rd_sync_1;
logic [FIFO_ADDR_BITS:0] wr_ptr_gray_rd_sync_2;
logic [FIFO_ADDR_BITS:0] wr_ptr_bin_rd_sync;

logic full_next;
logic empty_next;

logic ram_wr_en;
logic ram_rd_en;
logic [FIFO_WORD_BITS-1:0] wr_packet;
logic [FIFO_WORD_BITS-1:0] rd_packet;

function automatic logic [FIFO_ADDR_BITS:0] gray_to_bin(input logic [FIFO_ADDR_BITS:0] gray); //needed for tear_management
    logic [FIFO_ADDR_BITS:0] bin;
    begin
        bin[FIFO_ADDR_BITS] = gray[FIFO_ADDR_BITS];

        for (int i = FIFO_ADDR_BITS-1; i >= 0; i--) begin
            bin[i] = bin[i+1] ^ gray[i];
        end

        return bin;
    end
endfunction

assign wr_packet = {wr_skip, wr_sof, wr_sol, wr_eol, wr_pixel};

assign ram_wr_en = wr_en && !full;
assign ram_rd_en = rd_en && !empty;

assign wr_ptr_next = mem_wr_ptr + (ram_wr_en ? 1 : 0);
assign wr_ptr_gray_next = wr_ptr_next ^ (wr_ptr_next >> 1);

assign rd_ptr_next = mem_rd_ptr + (ram_rd_en ? 1 : 0);
assign rd_ptr_gray_next = rd_ptr_next ^ (rd_ptr_next >> 1);

assign full_next = (wr_ptr_gray_next == {~rd_ptr_gray_wr_sync_2[FIFO_ADDR_BITS:FIFO_ADDR_BITS-1], rd_ptr_gray_wr_sync_2[FIFO_ADDR_BITS-2:0]});
assign empty_next = (rd_ptr_gray_next == wr_ptr_gray_rd_sync_2);

assign rd_ptr_bin_wr_sync = gray_to_bin(rd_ptr_gray_wr_sync_2);
assign wr_ptr_bin_rd_sync = gray_to_bin(wr_ptr_gray_rd_sync_2);

assign wr_level = mem_wr_ptr - rd_ptr_bin_wr_sync;
assign rd_level = wr_ptr_bin_rd_sync - mem_rd_ptr;

assign almost_full = (wr_level >= (FIFO_DEPTH - ALMOST_FULL_MARGIN));
assign almost_empty = (rd_level <= ALMOST_EMPTY_MARGIN);

assign {rd_skip, rd_sof, rd_sol, rd_eol, rd_pixel} = rd_packet;

async_fifo_ram #(
    .DATA_BITS(FIFO_WORD_BITS),
    .ADDR_BITS(FIFO_ADDR_BITS)
) u_async_fifo_ram (
    .wr_clk(wr_clk),
    .wr_en(ram_wr_en),
    .wr_addr(mem_wr_ptr[FIFO_ADDR_BITS-1:0]),
    .wr_data(wr_packet),

    .rd_clk(rd_clk),
    .rd_en(ram_rd_en),
    .rd_addr(mem_rd_ptr[FIFO_ADDR_BITS-1:0]),
    .rd_data(rd_packet)
);

always_ff @ (posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        full <= 0;
        overflow <= 0;
        mem_wr_ptr <= 0;
        wr_ptr_gray <= 0;
        rd_ptr_gray_wr_sync_1 <= 0;
        rd_ptr_gray_wr_sync_2 <= 0;

    end else begin 
        overflow <= 0;

        rd_ptr_gray_wr_sync_1 <= rd_ptr_gray;
        rd_ptr_gray_wr_sync_2 <= rd_ptr_gray_wr_sync_1;

        if (wr_en && full) overflow <= 1;

        mem_wr_ptr <= wr_ptr_next;
        wr_ptr_gray <= wr_ptr_gray_next;
        full <= full_next;
    end
end

always_ff @ (posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        empty <= 1;
        underflow <= 0;
        mem_rd_ptr <= 0;
        rd_ptr_gray <= 0;
        wr_ptr_gray_rd_sync_1 <= 0;
        wr_ptr_gray_rd_sync_2 <= 0;

    end else begin
        underflow <= 0;

        wr_ptr_gray_rd_sync_1 <= wr_ptr_gray;
        wr_ptr_gray_rd_sync_2 <= wr_ptr_gray_rd_sync_1;

        if (rd_en && empty) underflow <= 1;

        mem_rd_ptr <= rd_ptr_next;
        rd_ptr_gray <= rd_ptr_gray_next;
        empty <= empty_next;
    end
end

endmodule
