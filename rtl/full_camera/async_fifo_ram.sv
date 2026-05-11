`timescale 1ns / 1ps

module async_fifo_ram #(
    parameter int DATA_BITS = 16,
    parameter int ADDR_BITS = 14
)(
    input logic wr_clk,
    input logic wr_en,
    input logic [ADDR_BITS-1:0] wr_addr,
    input logic [DATA_BITS-1:0] wr_data,

    input logic rd_clk,
    input logic rd_en,
    input logic [ADDR_BITS-1:0] rd_addr,
    output logic [DATA_BITS-1:0] rd_data
);

localparam int DEPTH = 1 << ADDR_BITS;

(* ram_style = "block" *) logic [DATA_BITS-1:0] fifo_mem [0:DEPTH-1];

always_ff @ (posedge wr_clk) begin
    if (wr_en) fifo_mem[wr_addr] <= wr_data;
end

always_ff @ (posedge rd_clk) begin
    if (rd_en) rd_data <= fifo_mem[rd_addr];
end

endmodule
