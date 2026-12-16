module debouncer (
    input  clk,
    input  rst_n,
    input  in,
    output out
);
  reg in_d, in_q;
  reg in_prev_d, in_prev_q;
  reg [7:0] cnt_d, cnt_q;
  reg out_d, out_q;

  always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
      in_q <= 1'b0;
      in_prev_q <= 1'b0;
      cnt_q <= 8'h00;
      out_q <= 1'b0;
    end else begin
      in_q <= in_d;
      in_prev_q <= in_prev_d;
      cnt_q <= cnt_d;
      out_q <= out_d;
    end
  end

  always @* begin
    in_d = in;
    in_prev_d = in_q;
    cnt_d = cnt_q;
    out_d = out_q;

    if (in_q ^ in_prev_q) cnt_d = 8'h00;
    else if (cnt_q != 8'hFF) cnt_d = cnt_q + 1;

    if (cnt_q == 8'hFF) out_d = in_prev_q;
  end

  assign out = out_q;
endmodule
