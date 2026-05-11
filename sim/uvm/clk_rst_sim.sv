`timescale 1ns / 1ps

module clk_rst(
    input  logic clk_100mhz,
    input  logic rst_btn,

    output logic vga_clk,
    output logic xclk,
    output logic rst_n,
    output logic clk_locked
);

logic [1:0] div_count;
logic [5:0] lock_count;

always_ff @ (posedge clk_100mhz) begin
    div_count <= div_count + 1;
    vga_clk <= div_count[1];
    xclk <= div_count[1];
end

always_ff @ (posedge clk_100mhz) begin
    if (rst_btn) begin
        lock_count <= 0;
        clk_locked <= 0;
    end else begin
        if (lock_count != 6'h3F) begin
            lock_count <= lock_count + 1;
            clk_locked <= 0;
        end else begin
            clk_locked <= 1;
        end
    end
end

assign rst_n = ~rst_btn && clk_locked;

endmodule
