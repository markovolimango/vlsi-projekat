module cpu #(
    parameter ADDR_WIDTH = 6,
    parameter DATA_WIDTH = 16
) (
    input                   clk,
    input                   rst_n,
    input  [DATA_WIDTH-1:0] mem,
    input  [DATA_WIDTH-1:0] in,
    output reg              we,
    output [ADDR_WIDTH-1:0] addr,
    output [DATA_WIDTH-1:0] data,
    output [DATA_WIDTH-1:0] out,
    output [ADDR_WIDTH-1:0] pc,
    output [ADDR_WIDTH-1:0] sp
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

    localparam ALU_ADD  = 3'b000;
    localparam ALU_SUB  = 3'b001;
    localparam ALU_MUL  = 3'b010;
    localparam ALU_DIV  = 3'b011;
    //#endregion

    //#region OUTPUTS
    reg [DATA_WIDTH-1:0] out_q, out_d;
    always @(posedge clk, negedge rst_n)
        if (!rst_n) out_q <= {DATA_WIDTH{1'b0}};
        else out_q <= out_d;
    assign pc   = pc_out;
    assign sp   = sp_out;
    assign addr = mar_out;
    assign data = mdr_out;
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
    localparam OP_JSR  = 4'b1101;
    localparam OP_RTS  = 4'b1110;
    localparam OP_STOP = 4'b1111;
    //#endregion

    //#region INSTRUCTION DECODER
    wire [3:0] ir_op = ir_out[31:28];
    wire [3:0] ir_x  = ir_out[27:24];
    wire [3:0] ir_y  = ir_out[23:20];
    wire [3:0] ir_z  = ir_out[19:16];
    wire [15:0] ir_c = ir_out[15:0];
    wire x_ind = ir_x[3], y_ind = ir_y[3], z_ind = ir_z[3];
    wire [ADDR_WIDTH-1:0] x_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_x[2:0]};
    wire [ADDR_WIDTH-1:0] y_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_y[2:0]};
    wire [ADDR_WIDTH-1:0] z_addr = {{(ADDR_WIDTH-3){1'b0}}, ir_z[2:0]};

    reg instr_uses_x, instr_uses_y, instr_uses_z, instr_is_valid, instr_uses_c;
    always @* begin
        {instr_uses_x, instr_uses_y, instr_uses_z, instr_is_valid, instr_uses_c} = 0;
        case(ir_op)
            OP_MOV: begin
                instr_uses_x = 1'b1; instr_uses_y = 1'b1;
                instr_is_valid = ir_z == 4'b0000 ? 1'b1 : 1'b0;
            end
            OP_ADD, OP_SUB, OP_MUL: begin
                instr_uses_x = 1'b1; instr_uses_y = 1'b1; instr_uses_z = 1'b1;
                instr_is_valid = 1'b1;
            end
            OP_IN, OP_OUT: begin
                instr_uses_x = 1'b1;
                instr_is_valid = 1'b1;
            end
            OP_JSR: begin
                instr_uses_c = 1'b1;
                instr_is_valid = 1'b1;
            end
            OP_RTS: begin
                instr_is_valid = 1;
            end
            OP_STOP: begin
                if (ir_x != 4'b0000) instr_uses_x = 1'b1;
                if (ir_y != 4'b0000) instr_uses_y = 1'b1;
                if (ir_z != 4'b0000) instr_uses_z = 1'b1;
                instr_is_valid = 1'b1;
            end
            default: ;
        endcase
    end
    //#endregion

    //#region STATES
    localparam S_INIT = 0;
    localparam S_FETCH = 1;
    localparam S_DECODE = 2;
    localparam S_LOAD_Y = 3;
    localparam S_LOAD_Z = 4;
    localparam S_LOAD_X = 5;
    localparam S_EXEC = 6;
    localparam S_IDLE = 15;
    //#endregion

    //#region FSM
    reg [3:0] state_d, state_q;
    reg [2:0] step_d, step_q;
    always @(posedge clk, negedge rst_n)
        if (!rst_n) begin
            state_q <= S_INIT;
            step_q  <= 0;
        end else begin
            state_q <= state_d;
            step_q  <= state_q == state_d ? step_d : 3'b000;
        end

    always @* begin
        {pc_ld,  pc_in, pc_inc        } = 0;
        {sp_ld,  sp_in, sp_inc, sp_dec} = 0;
        {ir_ld,  ir_in                } = 0;
        {mar_ld, mar_in               } = 0;
        {mdr_ld, mdr_in               } = 0;
        {a_ld,   a_in                 } = 0;
        {alu_a, alu_b, alu_oc} = 0;
        we = 0;
        out_d   = out_q;
        state_d = state_q;
        step_d  = step_q + 1;

        case(state_q)
            S_INIT: begin
                pc_in = 6'd8; pc_ld = 1'b1;
                sp_in = {ADDR_WIDTH{1'b1}}; sp_ld = 1'b1;
                state_d = S_FETCH;
            end

            S_FETCH: case(step_q)
                0: begin mar_in = pc_out; mar_ld = 1'b1; pc_inc = 1'b1; end
                1: ;
                2: begin ir_in = {mem, {DATA_WIDTH{1'b0}}}; ir_ld = 1'b1; end
                3: begin
                    if (!instr_uses_c) state_d = S_DECODE;
                    else begin mar_in = pc_out; mar_ld = 1'b1; pc_inc = 1'b1; end
                end
                4: ;
                5: begin ir_in = {ir_out[31:16], mem}; ir_ld = 1'b1; state_d = S_DECODE; end
                default: state_d = S_IDLE;
            endcase

            S_DECODE: state_d =
                !instr_is_valid ? S_IDLE
                : instr_uses_z  ? S_LOAD_Z
                : instr_uses_y  ? S_LOAD_Y
                : instr_uses_x  ? S_LOAD_X
                :                 S_EXEC;

            S_LOAD_Z: case(step_q)
                0: begin mar_in = z_addr; mar_ld = 1'b1; end
                1: ;
                2: begin
                    if (z_ind) begin mar_in = mem; mar_ld = 1'b1; end
                    else begin mdr_in = mem; mdr_ld = 1'b1; state_d = S_LOAD_Y; end
                end
                3: ;
                4: begin mdr_in = mem; mdr_ld = 1'b1; state_d = S_LOAD_Y; end
                default: state_d = S_IDLE;
            endcase

            S_LOAD_Y: case(step_q)
                0: begin mar_in = y_addr; mar_ld = 1'b1; end
                1: ;
                2: begin
                    if (y_ind) begin mar_in = mem; mar_ld = 1'b1; end
                    else begin a_in = mem; a_ld = 1'b1; state_d = S_LOAD_X; end
                end
                3: ;
                4: begin a_in = mem; a_ld = 1'b1; state_d = S_LOAD_X; end
                default: state_d = S_IDLE;
            endcase

            S_LOAD_X: case(step_q)
                0: begin mar_in = x_addr; mar_ld = 1'b1; if (!x_ind) state_d = S_EXEC; end
                1: ;
                2: begin mar_in = mem; mar_ld = 1'b1; state_d = S_EXEC; end
                default: state_d = S_IDLE;
            endcase

            S_EXEC: case(ir_op)
                OP_MOV: case(step_q)
                    0: begin mdr_in = a_out; mdr_ld = 1'b1; end
                    1: begin we = 1'b1; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_ADD, OP_SUB, OP_MUL: case(step_q)
                    0: begin
                        alu_a = a_out; alu_b = mdr_out; mdr_in = alu_f; mdr_ld = 1'b1;
                        case(ir_op)
                            OP_ADD: alu_oc = ALU_ADD;
                            OP_SUB: alu_oc = ALU_SUB;
                            OP_MUL: alu_oc = ALU_MUL;
                            default: state_d = S_IDLE;
                        endcase
                    end
                    1: begin we = 1'b1; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_IN: case(step_q)
                    0: begin mdr_in = in; mdr_ld = 1'b1; end
                    1: begin we = 1'b1; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_OUT: case(step_q)
                    0: ;
                    1: begin out_d = mem; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_JSR: case(step_q)
                    0: begin
                        mar_in = sp_out + 1'b1; mar_ld = 1'b1; mdr_in = pc_out; mdr_ld = 1'b1;
                        sp_dec = 1'b1; pc_in = ir_c; pc_ld = 1'b1;
                    end
                    1: begin we = 1'b1; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_RTS: case(step_q)
                    0: begin mar_in = sp_out; mar_ld = 1'b1; sp_inc = 1'b1; end
                    1: ;
                    2: begin pc_in = mem; pc_ld = 1'b1; state_d = S_FETCH; end
                    default: state_d = S_IDLE;
                endcase
                OP_STOP: case(step_q)
                    0: if (ir_x == 4'b0000) step_d = 2;
                    1: out_d = mem;
                    2: if (ir_y != 4'b0000) out_d = a_out;
                    3: begin if (ir_z != 4'b0000) out_d = mdr_out; state_d = S_IDLE; end
                    default: state_d = S_IDLE;
                endcase
                default: state_d = S_IDLE;
            endcase
            default: state_d = S_IDLE;
    endcase
    end
    //#endregion

endmodule
