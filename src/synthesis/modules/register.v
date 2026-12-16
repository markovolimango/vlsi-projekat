module register #(
    parameter DATA_WIDTH = 16
) (
    input clk,
    input rst_n,
    input cl,
    input ld,
    input [DATA_WIDTH-1:0] in,
    input inc,
    input dec,
    input sr,
    input ir,
    input sl,
    input il,
    output [DATA_WIDTH-1:0] out
);
  reg [DATA_WIDTH-1:0] out_d, out_q;

  always @(posedge clk, negedge rst_n)
    if (!rst_n) out_q <= {DATA_WIDTH{1'b0}};
    else out_q <= out_d;


  always @* begin
    out_d = out_q;
    if (cl) out_d = {DATA_WIDTH{1'b0}};
    else if (ld) out_d = in;
    else if (inc) out_d = out_q + 1'b1;
    else if (dec) out_d = out_q - 1'b1;
    else if (sr) out_d = {ir, out_q[DATA_WIDTH-1:1]};
    else if (sl) out_d = {out_q[DATA_WIDTH-2:0], il};
  end

  assign out = out_q;
endmodule
