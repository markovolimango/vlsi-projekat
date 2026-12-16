module cpu #(
    parameter ADDR_WIDTH = 6,
    parameter DATA_WIDTH = 16
) (
    input clk,
    input rst_n,
    input [DATA_WIDTH-1:0] mem,
    input [DATA_WIDTH-1:0] in,
    output reg we,
    output [ADDR_WIDTH-1:0] addr,
    output reg [DATA_WIDTH-1:0] data,
    output [DATA_WIDTH-1:0] out,
    output [ADDR_WIDTH-1:0] pc,
    output [ADDR_WIDTH-1:0] sp
);
  //#region CONSTANTS
  localparam OP_MOV = 4'b0000;
  localparam OP_ADD = 4'b0001;
  localparam OP_SUB = 4'b0010;
  localparam OP_MUL = 4'b0011;
  localparam OP_DIV = 4'b0100;
  localparam OP_IN = 4'b0111;
  localparam OP_OUT = 4'b1000;
  localparam OP_STOP = 4'b1111;

  localparam ALU_ADD = 3'b000;
  localparam ALU_SUB = 3'b001;
  localparam ALU_MUL = 3'b010;
  localparam ALU_DIV = 3'b011;

  localparam PC_START = 8;
  //#endregion

  //#region STATES
  localparam S_INIT = 5'd0;
  //#endregion

  //#region DATAPATH & REGISTERS
  reg pc_ld, pc_inc;
  reg  [ADDR_WIDTH-1:0] pc_in;
  wire [ADDR_WIDTH-1:0] pc_out;
  reg sp_ld, sp_inc, sp_dec;
  reg [ADDR_WIDTH-1:0] sp_in;
  wire [ADDR_WIDTH-1:0] sp_out;
  reg ir_ld;
  reg [2*DATA_WIDTH-1:0] ir_in;
  wire [2*DATA_WIDTH-1:0] ir_out;
  reg mar_ld;
  reg [ADDR_WIDTH-1:0] mar_in;
  wire [ADDR_WIDTH-1:0] mar_out;
  reg mdr_ld;
  reg [DATA_WIDTH-1:0] mdr_in;
  wire [DATA_WIDTH-1:0] mdr_out;
  reg a_ld;
  reg [DATA_WIDTH-1:0] a_in;
  wire [DATA_WIDTH-1:0] a_out;
  reg [2:0] alu_oc;
  wire [DATA_WIDTH-1:0] alu_f;

  register #(
      .DATA_WIDTH(ADDR_WIDTH)
  ) u_pc (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(pc_ld),
      .in(pc_in),
      .inc(pc_inc),
      .dec(1'b0),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(pc_out)
  );

  register #(
      .DATA_WIDTH(ADDR_WIDTH)
  ) u_sp (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(sp_ld),
      .in(sp_in),
      .inc(sp_inc),
      .dec(sp_dec),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(sp_out)
  );

  register #(
      .DATA_WIDTH(2 * DATA_WIDTH)
  ) u_ir (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(ir_ld),
      .in(ir_in),
      .inc(1'b0),
      .dec(1'b0),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(ir_out)
  );

  register #(
      .DATA_WIDTH(ADDR_WIDTH)
  ) u_mar (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(mar_ld),
      .in(mar_in),
      .inc(1'b0),
      .dec(1'b0),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(mar_out)
  );

  register #(
      .DATA_WIDTH(DATA_WIDTH)
  ) u_mdr (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(mdr_ld),
      .in(mdr_in),
      .inc(1'b0),
      .dec(1'b0),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(mdr_out)
  );

  register #(
      .DATA_WIDTH(DATA_WIDTH)
  ) u_a (
      .clk(clk),
      .rst_n(rst_n),
      .cl(1'b0),
      .ld(a_ld),
      .in(a_in),
      .inc(1'b0),
      .dec(1'b0),
      .sr(1'b0),
      .ir(1'b0),
      .sl(1'b0),
      .il(1'b0),
      .out(a_out)
  );

  alu #(
      .DATA_WIDTH(DATA_WIDTH)
  ) u_alu (
      .oc(alu_oc),
      .a (a_out),
      .b (mdr_out),
      .f (alu_f)
  );
  //#endregion

  //#region OUTPUTS & IR FIELDS
  reg [DATA_WIDTH-1:0] out_q, out_d;
  always @(posedge clk, negedge rst_n)
    if (!rst_n) out_q <= {DATA_WIDTH{1'b0}};
    else out_q <= out_d;

  assign pc   = pc_out;
  assign sp   = sp_out;
  assign addr = mar_out;
  assign out  = out_q;

  wire [3:0] ir_op = ir_out[31:28];
  wire [3:0] ir_x = ir_out[27:24];
  wire [3:0] ir_y = ir_out[23:20];
  wire [3:0] ir_z = ir_out[19:16];
  wire [DATA_WIDTH-1:0] ir_word2 = ir_out[15:0];
  //#endregion

  //#region FSM
  reg [4:0] state_q, state_d;
  always @(posedge clk, negedge rst_n)
    if (!rst_n) state_q <= S_INIT;
    else state_q <= state_d;

  always @* begin
    state_d = state_q;
    pc_ld = 1'b0;
    pc_inc = 1'b0;
    pc_in = pc_out;
    sp_ld = 1'b0;
    sp_inc = 1'b0;
    sp_dec = 1'b0;
    sp_in = sp_out;
    ir_ld = 1'b0;
    ir_in = ir_out;
    mar_ld = 1'b0;
    mar_in = mar_out;
    mdr_ld = 1'b0;
    mdr_in = mdr_out;
    a_ld = 1'b0;
    a_in = a_out;
    alu_oc = ALU_ADD;
    out_d = out_q;
    we = 1'b0;
    data = mdr_out;

    case (state_q)
      S_INIT: begin
        // Your states go here
      end
      default: state_d = S_INIT;
    endcase
  end
  //#endregion

endmodule
