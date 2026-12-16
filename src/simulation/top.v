module top;
  integer k;
  reg [2:0] oc;
  reg [3:0] a, b;
  wire [3:0] f;
  alu u_alu (
      .oc(oc),
      .a (a),
      .b (b),
      .f (f)
  );

  reg clk, rst_n, cl, ld, inc, dec, sr, ir, sl, il;
  reg  [3:0] in;
  wire [3:0] out;
  register u_register (
      .clk(clk),
      .rst_n(rst_n),
      .cl(cl),
      .ld(ld),
      .in(in),
      .inc(inc),
      .dec(dec),
      .sr(sr),
      .ir(ir),
      .sl(sl),
      .il(il),
      .out(out)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  always @(out)
    $strobe(
        "%5d | cl=%b, ld=%b, in=%b, inc=%b, dec=%b, sr=%b, ir=%b, sl=%b, il=%b | out=%b",
        $time,
        cl,
        ld,
        in,
        inc,
        dec,
        sr,
        ir,
        sl,
        il,
        out
    );

  initial begin
    $display("===== ALU =====");
    $display("1. Arithmetic:");
    $monitor("%5d | oc=%3b, a=%d, b=%d, f=%d", $time, oc, a, b, f);
    for (k = 0; k < (1 << 10); k = k + 1) begin
      {oc, a, b} = k;
      #10;
    end
    $stop;
    $display("2. Logical:");
    $monitor("%5d | oc=%3b, a=%4b, b=%4b, f=%4b", $time, oc, a, b, f);
    for (k = (1 << 10); k < (1 << 11); k = k + 1) begin
      {oc, a, b} = k;
      #10;
    end
    $monitoroff;
    $stop;

    $display("");
    $display("=== REGISTER ===");
    rst_n = 1'b0;
    #10 rst_n = 1'b1;
    repeat (1000) begin
      {cl, ld, in, inc, dec, sr, ir, sl, il} = $urandom;
      #10;
    end
    $finish;
  end
endmodule
