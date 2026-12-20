`timescale 1ns/1ps
module tb;
  reg clk = 0, rst_n = 0;
  reg [15:0] in;
  wire we; wire [5:0] addr, pc, sp; wire [15:0] data, out, mem;
  memory #(.FILE_NAME("x")) u_mem (.clk(clk), .we(we), .addr(addr), .data(data), .out(mem));
  cpu u_cpu (.clk(clk), .rst_n(rst_n), .mem(mem), .in(in), .we(we), .addr(addr), .data(data), .out(out), .pc(pc), .sp(sp));
  always #5 clk = ~clk;
  integer i, k; reg [15:0] ins [0:7];
  initial begin
    for (i = 0; i < 64; i = i + 1) u_mem.mem[i] = 0;
    if ($test$plusargs("t4")) begin
      u_mem.mem[1]=5; u_mem.mem[3]=7;
      u_mem.mem[8]=16'hD000;  u_mem.mem[9]=16'h000C;   // JSR 12
      u_mem.mem[10]=16'h8301;                          // OUT 3        -> 7
      u_mem.mem[11]=16'hF000;                          // STOP
      u_mem.mem[12]=16'hD000; u_mem.mem[13]=16'h0014;  // sub: JSR 20 (nested)
      u_mem.mem[14]=16'h1211;                          // ADD 2, 1, 1  (=10)
      u_mem.mem[15]=16'h8201;                          // OUT 2        -> 10
      u_mem.mem[16]=16'hE000;                          // RTS
      u_mem.mem[20]=16'h8101;                          // sub2: OUT 1  -> 5
      u_mem.mem[21]=16'hE000;                          // RTS
      $display("expect: 5 10 7, halt pc=12 sp=63");
    end else if ($test$plusargs("t3")) begin
      u_mem.mem[1]=5; u_mem.mem[2]=7; u_mem.mem[3]=28;
      u_mem.mem[8]=16'h0408; u_mem.mem[9]=16'h0064;   // MOV 4, #100
      u_mem.mem[10]=16'h8401;                          // OUT 4        -> 100
      u_mem.mem[11]=16'h1501; u_mem.mem[12]=16'h0003;  // ADD 5, #3, 1 -> 8
      u_mem.mem[13]=16'h8501;                          // OUT 5        -> 8
      u_mem.mem[14]=16'h2620; u_mem.mem[15]=16'h0002;  // SUB 6, 2, #2 -> 5
      u_mem.mem[16]=16'h8601;                          // OUT 6        -> 5
      u_mem.mem[17]=16'h5618; u_mem.mem[18]=16'h0015;  // BEQ 6, 1, 21 (taken)
      u_mem.mem[19]=16'h8401; u_mem.mem[20]=16'hF000;  // skipped
      u_mem.mem[21]=16'h6123;                          // BGT 1, 2, (3) not taken
      u_mem.mem[22]=16'hD000; u_mem.mem[23]=16'h001E;  // JSR 30
      u_mem.mem[24]=16'h8101;                          // OUT 1        -> 5
      u_mem.mem[25]=16'h6103;                          // BGT 1, 0, (3) taken -> 28
      u_mem.mem[26]=16'h8401; u_mem.mem[27]=16'hF000;  // skipped
      u_mem.mem[28]=16'hF456;                          // STOP 4,5,6   -> 100 8 5
      u_mem.mem[30]=16'h0720;                          // MOV 7, 2
      u_mem.mem[31]=16'h8701;                          // OUT 7        -> 7
      u_mem.mem[32]=16'hE000;                          // RTS
      $display("expect: 100 8 5 7 5 100 8 5, halt pc=29 sp=63");
    end else if ($test$plusargs("t2")) begin
      u_mem.mem[1]=5; u_mem.mem[5]=42; u_mem.mem[3]=6;
      u_mem.mem[8]=16'h0290; u_mem.mem[9]=16'h8201; u_mem.mem[10]=16'h0B20; u_mem.mem[11]=16'h8601;
      u_mem.mem[12]=16'h1229; u_mem.mem[13]=16'h8201; u_mem.mem[14]=16'h8B01; u_mem.mem[15]=16'hF123;
      $display("expect: 42 42 84 42 | 5 84 6");
    end else begin
      u_mem.mem[8]=16'h7101; u_mem.mem[9]=16'h8101; u_mem.mem[10]=16'h0210; u_mem.mem[11]=16'h1312;
      u_mem.mem[12]=16'h8301; u_mem.mem[13]=16'h7401; u_mem.mem[14]=16'h2334; u_mem.mem[15]=16'h0530;
      u_mem.mem[16]=16'h8501; u_mem.mem[17]=16'h7301; u_mem.mem[18]=16'h3553; u_mem.mem[19]=16'h8501;
      u_mem.mem[20]=16'hF000;
      $display("expect: 8 16 7 21");
    end
    ins[0]=8; ins[1]=9; ins[2]=3; k=0; in=ins[0];
    #12 rst_n = 1;
    #20000 $display("TIMEOUT"); $finish;
  end
  always @(posedge clk) if (we && u_cpu.ir_op==4'b0111) begin k=k+1; #1 in=ins[k]; end
  always @(posedge clk) if (out !== u_cpu.out_d) $display("t=%0t out <- %0d (pc=%0d)", $time, u_cpu.out_d, pc);
  always @(posedge clk) if (u_cpu.state_q == 4'd15) begin $display("HALT at pc=%0d sp=%0d mem2=%0d mem6=%0d", pc, sp, u_mem.mem[2], u_mem.mem[6]); $finish; end
endmodule
