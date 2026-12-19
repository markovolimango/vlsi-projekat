module top #(
    parameter DIVISOR = 50_000_000,
    parameter FILE_NAME = "mem_init.mif",
    parameter ADDR_WIDTH = 6,
    parameter DATA_WIDTH = 16
) (
    input clk,
    input rst_n,  // not connected by the board wrappers: reset comes from sw[9]
    input [1:0] kbd,  // practical exam (PS/2), unused in PO2
    input [2:0] btn,
    input [9:0] sw,
    output [13:0] mnt,  // practical exam (VGA), unused in PO2
    output [9:0] led,
    output [27:0] hex
);
  wire rst = sw[9];  // reset switch, active low like rst_n
  wire slow_clk;

  wire we;
  wire [ADDR_WIDTH-1:0] addr, pc, sp;
  wire [DATA_WIDTH-1:0] data, mem, out;

  clk_div #(
      .DIVISOR(DIVISOR)
  ) u_clk_div (
      .clk  (clk),
      .rst_n(rst),
      .out  (slow_clk)
  );

  memory #(
      .FILE_NAME (FILE_NAME),
      .ADDR_WIDTH(ADDR_WIDTH),
      .DATA_WIDTH(DATA_WIDTH)
  ) u_memory (
      .clk (slow_clk),
      .we  (we),
      .addr(addr),
      .data(data),
      .out (mem)
  );

  cpu #(
      .ADDR_WIDTH(ADDR_WIDTH),
      .DATA_WIDTH(DATA_WIDTH)
  ) u_cpu (
      .clk  (slow_clk),
      .rst_n(rst),
      .mem  (mem),
      .in   ({{(DATA_WIDTH - 4) {1'b0}}, sw[3:0]}),
      .we   (we),
      .addr (addr),
      .data (data),
      .out  (out),
      .pc   (pc),
      .sp   (sp)
  );

  assign led = {5'b00000, out[4:0]};
  assign mnt = 14'b0;

  // PC on hex[13:0], SP on hex[27:14]
  wire [3:0] pc_ones, pc_tens, sp_ones, sp_tens;

  bcd u_bcd_pc (
      .in  (pc),
      .ones(pc_ones),
      .tens(pc_tens)
  );

  bcd u_bcd_sp (
      .in  (sp),
      .ones(sp_ones),
      .tens(sp_tens)
  );

  ssd u_ssd_pc_ones (
      .in (pc_ones),
      .out(hex[6:0])
  );

  ssd u_ssd_pc_tens (
      .in (pc_tens),
      .out(hex[13:7])
  );

  ssd u_ssd_sp_ones (
      .in (sp_ones),
      .out(hex[20:14])
  );

  ssd u_ssd_sp_tens (
      .in (sp_tens),
      .out(hex[27:21])
  );
endmodule
