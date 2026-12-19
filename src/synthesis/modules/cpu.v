module cpu #(
    parameter ADDR_WIDTH = 6,
    parameter DATA_WIDTH = 16
) (
    input                       clk,
    input                       rst_n,
    input      [DATA_WIDTH-1:0] mem,
    input      [DATA_WIDTH-1:0] in,
    output reg we,
    output     [ADDR_WIDTH-1:0] addr,
    output reg [DATA_WIDTH-1:0] data,
    output     [DATA_WIDTH-1:0] out,
    output     [ADDR_WIDTH-1:0] pc,
    output     [ADDR_WIDTH-1:0] sp
);
    //#region REGISTERS & ALU
    reg pc_ld, pc_inc;
    reg [ADDR_WIDTH-1:0] pc_in;
    wire [ADDR_WIDTH-1:0] pc_out;
    register #(.DATA_WIDTH(ADDR_WIDTH)) u_pc (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(pc_ld), .in(pc_in), .inc(pc_inc), .dec(1'b0),
        .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(pc_out));
    reg sp_ld, sp_inc, sp_dec;
    reg [ADDR_WIDTH-1:0] sp_in;
    wire [ADDR_WIDTH-1:0] sp_out;
    register #(.DATA_WIDTH(ADDR_WIDTH)) u_sp (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(sp_ld), .in(sp_in), .inc(sp_inc), .dec(sp_dec),
        .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(sp_out));
    reg ir_ld;
    reg [2*DATA_WIDTH-1:0] ir_in;
    wire [2*DATA_WIDTH-1:0] ir_out;
    register #(.DATA_WIDTH(2 * DATA_WIDTH)) u_ir (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(ir_ld), .in(ir_in), .inc(1'b0),
        .dec(1'b0), .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(ir_out));
    reg mar_ld;
    reg [ADDR_WIDTH-1:0] mar_in;
    wire [ADDR_WIDTH-1:0] mar_out;
    register #(.DATA_WIDTH(ADDR_WIDTH)) u_mar (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(mar_ld), .in(mar_in), .inc(1'b0), .dec(1'b0),
        .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(mar_out));
    reg mdr_ld;
    reg [DATA_WIDTH-1:0] mdr_in;
    wire [DATA_WIDTH-1:0] mdr_out;
    register #(.DATA_WIDTH(DATA_WIDTH)) u_mdr (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(mdr_ld), .in(mdr_in), .inc(1'b0), .dec(1'b0),
        .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(mdr_out));
    reg a_ld;
    reg [DATA_WIDTH-1:0] a_in;
    wire [DATA_WIDTH-1:0] a_out;
    register #(.DATA_WIDTH(DATA_WIDTH)) u_a (
        .clk(clk), .rst_n(rst_n), .cl(1'b0), .ld(a_ld), .in(a_in), .inc(1'b0), .dec(1'b0),
        .sr(1'b0), .ir(1'b0), .sl(1'b0), .il(1'b0), .out(a_out));
    reg [2:0] alu_oc;
    reg [DATA_WIDTH-1:0] alu_a, alu_b;
    wire [DATA_WIDTH-1:0] alu_f;
    alu #(.DATA_WIDTH(DATA_WIDTH)) u_alu (
        .oc(alu_oc), .a (alu_a), .b (alu_b), .f (alu_f));
    //#endregion

    //#region OUTPUTS
    reg [DATA_WIDTH-1:0] out_q, out_d;
    always @(posedge clk, negedge rst_n)
        if (!rst_n) out_q <= {DATA_WIDTH{1'b0}};
        else out_q <= out_d;
    assign pc   = pc_out;
    assign sp   = sp_out;
    assign addr = mar_out;
    assign out  = out_q;
    //#endregion

    //#region OPCODES
    localparam OP_MOV  = 4'b0000;
    localparam OP_ADD  = 4'b0001;
    localparam OP_SUB  = 4'b0010;
    localparam OP_MUL  = 4'b0011;
    localparam OP_DIV  = 4'b0100;
    localparam OP_IN   = 4'b0111;
    localparam OP_OUT  = 4'b1000;
    localparam OP_STOP = 4'b1111;
    //#endregion

    //#region INSTRUCTION DECODER
    wire [3:0] ir_op = ir_out[31:28];
    wire [3:0] ir_x  = ir_out[27:24];
    wire [3:0] ir_y  = ir_out[23:20];
    wire [3:0] ir_z  = ir_out[19:16];
    wire x_ind = ir_x[3], y_ind = ir_y[3], z_ind = ir_z[3];
    wire [ADDR_WIDTH-1:0] x_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_x[2:0]};
    wire [ADDR_WIDTH-1:0] y_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_y[2:0]};
    wire [ADDR_WIDTH-1:0] z_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_z[2:0]};

    reg [3:0] instr_flags;
    wire instr_uses_x, instr_uses_y, instr_uses_z, instr_is_valid;
    assign {instr_uses_x, instr_uses_y, instr_uses_z, instr_is_valid} = instr_flags;
    always @* case(ir_op)
        OP_MOV:                 instr_flags = 4'b1101;
        OP_ADD, OP_SUB, OP_MUL: instr_flags = 4'b1111;
        OP_IN, OP_OUT:          instr_flags = 4'b1001;
        OP_STOP:                instr_flags = 4'b0001;
        default:                instr_flags = 4'b0000;
    endcase
    //#endregion

endmodule
