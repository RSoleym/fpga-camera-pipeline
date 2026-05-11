`timescale 1ns / 1ps

module sobel_core(
    input logic clk,
    input logic rst_n,
    input logic window_valid,
    input logic window_has_skip,
    input logic [11:0] p00,
    input logic [11:0] p01,
    input logic [11:0] p02,
    input logic [11:0] p10,
    input logic [11:0] p11,
    input logic [11:0] p12,
    input logic [11:0] p20,
    input logic [11:0] p21,
    input logic [11:0] p22,

    output logic sobel_valid,
    output logic [11:0] sobel_pixel
);

logic [5:0] g00;
logic [5:0] g01;
logic [5:0] g02;
logic [5:0] g10;
logic [5:0] g11;
logic [5:0] g12;
logic [5:0] g20;
logic [5:0] g21;
logic [5:0] g22;

logic signed [10:0] gx;
logic signed [10:0] gy;

logic [10:0] abs_gx;
logic [10:0] abs_gy;
logic [11:0] edge_mag;
logic [3:0] edge_pixel;

function automatic logic [5:0] rgb444_to_gray(input logic [11:0] pixel);
    logic [3:0] red;
    logic [3:0] green;
    logic [3:0] blue;
    begin
        red = pixel[11:8];
        green = pixel[7:4];
        blue = pixel[3:0];

        rgb444_to_gray = red + (green << 1) + blue;
    end
endfunction

always_comb begin
    g00 = rgb444_to_gray(p00);
    g01 = rgb444_to_gray(p01);
    g02 = rgb444_to_gray(p02);
    g10 = rgb444_to_gray(p10);
    g11 = rgb444_to_gray(p11);
    g12 = rgb444_to_gray(p12);
    g20 = rgb444_to_gray(p20);
    g21 = rgb444_to_gray(p21);
    g22 = rgb444_to_gray(p22);

    gx = -$signed({5'b0, g00}) + $signed({5'b0, g02}) - ($signed({5'b0, g10}) <<< 1) + ($signed({5'b0, g12}) <<< 1) - $signed({5'b0, g20}) + $signed({5'b0, g22});
    gy =  $signed({5'b0, g00}) + ($signed({5'b0, g01}) <<< 1) + $signed({5'b0, g02}) - $signed({5'b0, g20}) - ($signed({5'b0, g21}) <<< 1) - $signed({5'b0, g22});

    if (gx < 0) abs_gx = -gx;
    else abs_gx = gx;

    if (gy < 0) abs_gy = -gy;
    else abs_gy = gy;

    edge_mag = abs_gx + abs_gy;

    if (edge_mag[11:8] != 0) edge_pixel = 4'hF;
    else edge_pixel = edge_mag[7:4];
end

always_ff @ (posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sobel_valid <= 0;
        sobel_pixel <= 0;

    end else begin
        sobel_valid <= window_valid;
        if (window_valid && !window_has_skip) sobel_pixel <= {edge_pixel, edge_pixel, edge_pixel};
        else sobel_pixel <= 0;
        
    end
end

endmodule