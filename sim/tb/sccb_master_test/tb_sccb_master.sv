`timescale 1ns / 1ps

module tb_sccb_master;

logic clk;
logic rst_n;
logic start;
logic [7:0] reg_addr;
logic [7:0] reg_data;

logic busy;
logic done;
logic error;
logic sioc;

tri1 siod;
logic cam_ack_drive;

sccb_test_top dut (
    .clk(clk),
    .rst_n(rst_n),
    .start(start),
    .reg_addr(reg_addr),
    .reg_data(reg_data),
    .busy(busy),
    .done(done),
    .error(error),
    .sioc(sioc),
    .siod(siod)
);

assign cam_ack_drive = (dut.sccb_state == 3'd3);
assign siod = cam_ack_drive ? 1'b0 : 1'bz;

always #20 clk = ~clk;

initial begin
    clk = 0;
    rst_n = 0;
    start = 0;
    reg_addr = 8'h12;
    reg_data = 8'h80;

    #200;
    rst_n = 1;

    #200;
    start = 1;
    #40;
    start = 0;

    wait(done);

    #200;

    if (error)
        $display("TEST FAILED: SCCB error detected");
    else
        $display("TEST PASSED: SCCB write completed");

    $finish;
end

endmodule