module clk_div #(
    parameter DIVISOR = 50_000_000
) (
    input  clk,
    input  rst_n,
    output out
);
  localparam CNT_WIDTH = $clog2(DIVISOR);

  reg [CNT_WIDTH-1:0] cnt_d, cnt_q;
  reg out_d, out_q;

  always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
      cnt_q <= {CNT_WIDTH{1'b0}};
      out_q <= 1'b0;
    end else begin
      cnt_q <= cnt_d;
      out_q <= out_d;
    end
  end

  always @* begin
    cnt_d = cnt_q + 1'b1;
    out_d = out_q;
    if (cnt_q == DIVISOR / 2 - 1) begin
      out_d = ~out_q;
      cnt_d = {CNT_WIDTH{1'b0}};
    end
  end

  assign out = out_q;
endmodule
