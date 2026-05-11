`timescale 1ns / 1ps

module async_fifo_tb;

localparam int DATA_BITS = 12;
localparam int FLAG_BITS = 3;
localparam int FIFO_ADDR_BITS = 2; // 2^2 = 4 entries for sim only

logic wr_clk;
logic wr_rst_n;
logic wr_en;
logic [DATA_BITS-1:0] wr_pixel;
logic wr_sof;
logic wr_sol;
logic wr_eol;

logic full;
logic overflow;

logic rd_clk;
logic rd_rst_n;
logic rd_en;
logic [DATA_BITS-1:0] rd_pixel;
logic rd_sof;
logic rd_sol;
logic rd_eol;
logic empty;
logic underflow;

async_fifo #(
    .DATA_BITS(DATA_BITS),
    .FLAG_BITS(FLAG_BITS),
    .FIFO_ADDR_BITS(FIFO_ADDR_BITS)
) dut (
    .wr_clk(wr_clk),
    .wr_rst_n(wr_rst_n),
    .wr_en(wr_en),
    .wr_pixel(wr_pixel),
    .wr_sof(wr_sof),
    .wr_sol(wr_sol),
    .wr_eol(wr_eol),

    .full(full),
    .overflow(overflow),

    .rd_clk(rd_clk),
    .rd_rst_n(rd_rst_n),
    .rd_en(rd_en),

    .rd_pixel(rd_pixel),
    .rd_sof(rd_sof),
    .rd_sol(rd_sol),
    .rd_eol(rd_eol),
    .empty(empty),
    .underflow(underflow)
);

initial wr_clk = 0;
always #20 wr_clk = ~wr_clk; //25 MHz

initial rd_clk = 0;
always #21 rd_clk = ~rd_clk; //Similar but different clk speed

initial begin
    wr_rst_n = 0;
    rd_rst_n = 0;

    wr_en = 0;
    wr_pixel = 0;
    wr_sof = 0;
    wr_sol = 0;
    wr_eol = 0;

    rd_en = 0;

    reset_fifo();

    $display("TEST 1: Underflow test");
    test_underflow();

    reset_fifo();

    $display("TEST 2: Write/read order + flags test");

    write_packet(12'hA11, 1'b1, 1'b1, 1'b0);
    write_packet(12'hB22, 1'b0, 1'b0, 1'b0);
    write_packet(12'hC33, 1'b0, 1'b0, 1'b1);

    read_expect(12'hA11, 1'b1, 1'b1, 1'b0);
    read_expect(12'hB22, 1'b0, 1'b0, 1'b0);
    read_expect(12'hC33, 1'b0, 1'b0, 1'b1);

    wait_for_empty();

    reset_fifo();

    $display("TEST 3: Overflow test");
    test_overflow();

    $display("ALL FIFO TESTS PASSED");

    #100;
    $finish;
end

task automatic reset_fifo();
begin
    wr_en = 0;
    rd_en = 0;

    wr_pixel = 0;
    wr_sof = 0;
    wr_sol = 0;
    wr_eol = 0;

    wr_rst_n = 0;
    rd_rst_n = 0;

    repeat (5) @(posedge wr_clk);

    wr_rst_n = 1;
    rd_rst_n = 1;

    repeat (5) @(posedge wr_clk);
    repeat (5) @(posedge rd_clk);
end
endtask

task automatic write_packet(
    input logic [DATA_BITS-1:0] pixel,
    input logic sof,
    input logic sol,
    input logic eol
);
begin
    @(negedge wr_clk);

    wr_pixel = pixel;
    wr_sof = sof;
    wr_sol = sol;
    wr_eol = eol;
    wr_en = 1;

    @(negedge wr_clk);

    wr_en = 0;
    wr_pixel = 0;
    wr_sof = 0;
    wr_sol = 0;
    wr_eol = 0;
end
endtask

task automatic read_expect(
    input logic [DATA_BITS-1:0] exp_pixel,
    input logic exp_sof,
    input logic exp_sol,
    input logic exp_eol
);
begin
    wait_for_not_empty();

    @(negedge rd_clk);
    rd_en = 1;

    @(posedge rd_clk);
    #1;

    if ({rd_sof, rd_sol, rd_eol, rd_pixel} !== {exp_sof, exp_sol, exp_eol, exp_pixel}) begin
        $display("FAILED READ");
        $display("Expected: SOF=%0b SOL=%0b EOL=%0b PIXEL=%h", exp_sof, exp_sol, exp_eol, exp_pixel);
        $display("Got: SOF=%0b SOL=%0b EOL=%0b PIXEL=%h", rd_sof, rd_sol, rd_eol, rd_pixel);
        $fatal(1);
    end else begin
        $display("PASS READ: SOF=%0b SOL=%0b EOL=%0b PIXEL=%h", rd_sof, rd_sol, rd_eol, rd_pixel);
    end

    @(negedge rd_clk);
    rd_en = 0;
end
endtask

task automatic test_underflow();
begin
    wait_for_empty();

    @(negedge rd_clk);
    rd_en = 1;

    @(posedge rd_clk);
    #1;

    if (!underflow) begin
        $display("FAILED: underflow did not go high");
        $fatal(1);
    end else begin
        $display("PASS: underflow detected");
    end

    @(negedge rd_clk);
    rd_en = 0;

    repeat (3) @(posedge rd_clk);
end
endtask

task automatic test_overflow();
begin
    write_packet(12'h111, 1'b1, 1'b1, 1'b0);
    write_packet(12'h222, 1'b0, 1'b0, 1'b0);
    write_packet(12'h333, 1'b0, 1'b0, 1'b0);
    write_packet(12'h444, 1'b0, 1'b0, 1'b1);

    wait_for_full();

    @(negedge wr_clk);

    wr_pixel = 12'hEEE;
    wr_sof = 0;
    wr_sol = 0;
    wr_eol = 0;
    wr_en = 1;

    @(posedge wr_clk);
    #1;

    if (!overflow) begin
        $display("FAILED: overflow did not go high");
        $fatal(1);
    end else begin
        $display("PASS: overflow detected");
    end

    @(negedge wr_clk);

    wr_en = 0;
    wr_pixel = 0;
    wr_sof = 0;
    wr_sol = 0;
    wr_eol = 0;

    read_expect(12'h111, 1'b1, 1'b1, 1'b0);
    read_expect(12'h222, 1'b0, 1'b0, 1'b0);
    read_expect(12'h333, 1'b0, 1'b0, 1'b0);
    read_expect(12'h444, 1'b0, 1'b0, 1'b1);
end
endtask

task automatic wait_for_not_empty();
int timeout;
begin
    timeout = 0;

    while (empty && timeout < 30) begin
        @(posedge rd_clk);
        timeout++;
    end

    if (empty) begin
        $display("FAILED: FIFO stayed empty too long");
        $fatal(1);
    end
end
endtask

task automatic wait_for_empty();
int timeout;
begin
    timeout = 0;

    while (!empty && timeout < 30) begin
        @(posedge rd_clk);
        timeout++;
    end

    if (!empty) begin
        $display("FAILED: FIFO did not become empty");
        $fatal(1);
    end
end
endtask

task automatic wait_for_full();
int timeout;
begin
    timeout = 0;

    while (!full && timeout < 30) begin
        @(posedge wr_clk);
        timeout++;
    end

    if (!full) begin
        $display("FAILED: FIFO did not become full");
        $fatal(1);
    end
end
endtask

endmodule