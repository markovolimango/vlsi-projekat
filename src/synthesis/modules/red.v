module red (
    input  clk,
    input  rst_n,
    input  in,
    output out
);
  reg in_d, in_q;
  reg in_prev_d, in_prev_q;

  always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
      in_q <= 0;
      in_prev_q <= 0;
    end else begin
      in_q <= in_d;
      in_prev_q <= in_prev_d;
    end
  end

  always @* begin
    in_prev_d = in_q;
    in_d = in;
  end

  assign out = in_q & ~in_prev_q;
endmodule
