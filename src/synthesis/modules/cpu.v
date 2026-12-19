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
  localparam OP_MOV   = 4'b0000;
  localparam OP_ADD   = 4'b0001;
  localparam OP_SUB   = 4'b0010;
  localparam OP_MUL   = 4'b0011;
  localparam OP_DIV   = 4'b0100;
  localparam OP_BEQ   = 4'b0101;
  localparam OP_BGT   = 4'b0110;
  localparam OP_IN    = 4'b0111;
  localparam OP_OUT   = 4'b1000;
  localparam OP_JSR   = 4'b1101;
  localparam OP_RTS   = 4'b1110;
  localparam OP_STOP  = 4'b1111;

  localparam ALU_ADD  = 3'b000;
  localparam ALU_SUB  = 3'b001;
  localparam ALU_MUL  = 3'b010;
  localparam ALU_DIV  = 3'b011;
  //#endregion

  //#region STATES
  localparam S_INIT   = 4'd0;
  localparam S_FETCH  = 4'd1;
  localparam S_DECODE = 4'd2;
  localparam S_LOAD_Y = 4'd3;  // Y's value -> A
  localparam S_LOAD_Z = 4'd4;  // Z's value -> MDR
  localparam S_ADDR_X = 4'd5;  // X's address -> MAR
  localparam S_EXEC   = 4'd6;
  localparam S_STOP   = 4'd7;
  localparam S_HALT   = 4'd8;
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

  // operand field -> direct address (bit 3 is D/I, bits 2:0 the address)
  wire [ADDR_WIDTH-1:0] x_addr = {{(ADDR_WIDTH - 3) {1'b0}}, ir_x[2:0]};
  wire [ADDR_WIDTH-1:0] y_addr = {{(ADDR_WIDTH - 3) {1'b0}}, ir_y[2:0]};
  wire [ADDR_WIDTH-1:0] z_addr = {{(ADDR_WIDTH - 3) {1'b0}}, ir_z[2:0]};
  wire [ADDR_WIDTH-1:0] mem_ptr = mem[ADDR_WIDTH-1:0];  // pointer read from memory
  wire is_y_const = (ir_y == 4'b0000);  // operand field 0000 marks a constant
  wire is_z_const = (ir_z == 4'b0000);
  //#endregion

  //#region INSTRUCTION CLASSES
  // MOV x, y (type 1: Z = 0000) / MOV x, #c (type 2: Z = 1000, c in word 2)
  wire cls_adr2 = (ir_op == OP_MOV) && (ir_z == 4'b0000 || ir_z == 4'b1000);
  wire is_mov_const = (ir_z == 4'b1000);
  // ADD/SUB/MUL x, y, z; Y or Z = 0000 means "constant in word 2"
  wire cls_adr3 = (ir_op == OP_ADD) || (ir_op == OP_SUB) || (ir_op == OP_MUL);
  // IN/OUT x with constant length 1 (longer lengths = arrays, not supported)
  wire cls_adr1 = ((ir_op == OP_IN) || (ir_op == OP_OUT)) && !ir_y[3] && ({ir_y[2:0], ir_z} == 7'd1);
  // BEQ/BGT x, y, target: target in word 2 (Z = 1000) or in mem[Z] (Z = 0aaa)
  wire cls_branch = ((ir_op == OP_BEQ) || (ir_op == OP_BGT)) && (ir_z == 4'b1000 || !ir_z[3]);
  wire is_target_w2 = (ir_z == 4'b1000);

  // JSR/RTS: no operand fields (JSR's target is in word 2)
  wire cls_noadr = (ir_op == OP_JSR) || (ir_op == OP_RTS);

  // which operand phases the instruction goes through
  wire use_y = (cls_adr2 && !is_mov_const) || cls_adr3 || cls_branch;  // S_LOAD_Y: Y's value -> A
  wire use_z = cls_adr3;  // S_LOAD_Z: Z's value -> MDR
  wire use_x = cls_adr1 || cls_adr2 || cls_adr3 || cls_branch;  // S_ADDR_X: X's address -> MAR

  // does the instruction have a second word?
  wire has_w2 = (cls_adr2 && is_mov_const) || (cls_adr3 && (is_y_const || is_z_const)) ||
                (cls_branch && is_target_w2) || (ir_op == OP_JSR);

  // STOP: which operand is being printed (0 = X, 1 = Y, 2 = Z)
  reg [1:0] sel_q, sel_d;
  wire [3:0] sel_field = (sel_q == 2'd0) ? ir_x : (sel_q == 2'd1) ? ir_y : ir_z;
  wire [ADDR_WIDTH-1:0] sel_addr = {{(ADDR_WIDTH - 3) {1'b0}}, sel_field[2:0]};
  //#endregion

  //#region FSM
  reg [3:0] state_q, state_d;
  reg [2:0] step_q, step_d;
  always @(posedge clk, negedge rst_n)
    if (!rst_n) begin
      state_q <= S_INIT;
      step_q  <= 0;
      sel_q   <= 0;
    end else begin
      state_q <= state_d;
      step_q  <= (state_d != state_q) ? 0 : step_d;  // entering a new state starts at step 0
      sel_q   <= sel_d;
    end

  always @* begin
    //#region FSM/defaults
    state_d = state_q;
    step_d = step_q + 1'b1;
    sel_d = sel_q;
    pc_ld = 1'b0;
    pc_inc = 1'b0;
    pc_in = {ADDR_WIDTH{1'b0}};
    sp_ld = 1'b0;
    sp_inc = 1'b0;
    sp_dec = 1'b0;
    sp_in = {ADDR_WIDTH{1'b0}};
    ir_ld = 1'b0;
    ir_in = {mem, {DATA_WIDTH{1'b0}}};
    mar_ld = 1'b0;
    mar_in = pc_out;
    mdr_ld = 1'b0;
    mdr_in = mem;
    a_ld = 1'b0;
    a_in = mem;
    alu_oc = ALU_ADD;
    out_d = out_q;
    we = 1'b0;
    data = a_out;
    //#endregion

    case (state_q)
      S_INIT: begin
        pc_in   = 6'd8;
        pc_ld   = 1'b1;
        sp_in   = {ADDR_WIDTH{1'b1}};
        sp_ld   = 1'b1;
        state_d = S_FETCH;
      end

      //#region FSM/fetch
      S_FETCH:
      case (step_q)
        0: begin  // MAR <- PC, PC++
          mar_ld = 1'b1;
          pc_inc = 1'b1;
        end
        1: ;  // memory reads
        2: begin  // IR[31:16] <- mem
          ir_ld = 1'b1;
        end
        3:
        if (has_w2) begin  // second word: MAR <- PC, PC++
          mar_ld = 1'b1;
          pc_inc = 1'b1;
        end else state_d = S_DECODE;
        4: ;  // memory reads
        5: begin  // IR[15:0] <- mem
          ir_in   = {ir_out[31:16], mem};
          ir_ld   = 1'b1;
          state_d = S_DECODE;
        end
        default: state_d = S_HALT;
      endcase

      S_DECODE:
      if (cls_adr2 && is_mov_const) begin  // MOV x, #c: A <- c
        a_in    = ir_word2;
        a_ld    = 1'b1;
        state_d = S_ADDR_X;
      end else if (use_y) state_d = S_LOAD_Y;
      else if (use_x) state_d = S_ADDR_X;
      else if (cls_noadr) state_d = S_EXEC;
      else if (ir_op == OP_STOP) begin
        sel_d   = 2'd0;
        state_d = S_STOP;
      end else state_d = S_HALT;  // DIV, arrays, unknown opcodes
      //#endregion

      //#region FSM/operands
      S_LOAD_Y:
      case (step_q)
        0:
        if (is_y_const) begin  // constant: word 2 (branches: constant 0)
          a_in    = cls_branch ? {DATA_WIDTH{1'b0}} : ir_word2;
          a_ld    = 1'b1;
          state_d = use_z ? S_LOAD_Z : S_ADDR_X;
        end else begin  // MAR <- Y
          mar_in = y_addr;
          mar_ld = 1'b1;
        end
        1: ;  // memory reads
        2:
        if (ir_y[3]) begin  // indirect: MAR <- pointer
          mar_in = mem_ptr;
          mar_ld = 1'b1;
        end else begin  // direct: A <- mem, done
          a_ld    = 1'b1;
          state_d = use_z ? S_LOAD_Z : S_ADDR_X;
        end
        3: ;  // memory reads
        4: begin  // A <- mem
          a_ld    = 1'b1;
          state_d = use_z ? S_LOAD_Z : S_ADDR_X;
        end
        default: state_d = S_HALT;
      endcase

      S_LOAD_Z:
      case (step_q)
        0:
        if (is_z_const) begin  // constant: word 2
          mdr_in  = ir_word2;
          mdr_ld  = 1'b1;
          state_d = S_ADDR_X;
        end else begin  // MAR <- Z
          mar_in = z_addr;
          mar_ld = 1'b1;
        end
        1: ;  // memory reads
        2:
        if (ir_z[3]) begin  // indirect: MAR <- pointer
          mar_in = mem_ptr;
          mar_ld = 1'b1;
        end else begin  // direct: MDR <- mem, done
          mdr_ld  = 1'b1;
          state_d = S_ADDR_X;
        end
        3: ;  // memory reads
        4: begin  // MDR <- mem
          mdr_ld  = 1'b1;
          state_d = S_ADDR_X;
        end
        default: state_d = S_HALT;
      endcase

      S_ADDR_X:
      case (step_q)
        0: begin  // MAR <- X
          mar_in = x_addr;
          mar_ld = 1'b1;
          if (!ir_x[3]) state_d = S_EXEC;  // direct: done
        end
        1: ;  // memory reads the pointer
        2: begin  // MAR <- pointer
          mar_in  = mem_ptr;
          mar_ld  = 1'b1;
          state_d = S_EXEC;
        end
        default: state_d = S_HALT;
      endcase
      //#endregion

      //#region FSM/execute (MAR = X's address, A = Y, MDR = Z)
      S_EXEC:
      if (cls_adr2) begin  // mem[X] <- A
        we = 1'b1;
        state_d = S_FETCH;
      end else if (cls_adr3) begin  // mem[X] <- A op MDR
        case (ir_op)
          OP_ADD:  alu_oc = ALU_ADD;
          OP_SUB:  alu_oc = ALU_SUB;
          default: alu_oc = ALU_MUL;
        endcase
        data = alu_f;
        we = 1'b1;
        state_d = S_FETCH;
      end else if (cls_adr1 && ir_op == OP_IN) begin  // mem[X] <- in
        data = in;
        we = 1'b1;
        state_d = S_FETCH;
      end else if (cls_adr1) begin  // OUT: out <- mem[X]
        case (step_q)
          0: ;  // memory reads
          1: begin
            out_d   = mem;
            state_d = S_FETCH;
          end
          default: state_d = S_HALT;
        endcase
      end else if (cls_branch) begin  // A = y, MAR = X's address
        case (step_q)
          0: ;  // memory reads mem[X]
          1: begin  // MDR <- x (X = 0000 is the constant 0)
            mdr_in = (ir_x == 4'b0000) ? {DATA_WIDTH{1'b0}} : mem;
            mdr_ld = 1'b1;
          end
          2:
          if (!((ir_op == OP_BEQ) ? (mdr_out == a_out) : (mdr_out > a_out)))
            state_d = S_FETCH;  // condition false: no jump
          else if (is_target_w2) begin  // PC <- word 2
            pc_in   = ir_word2[ADDR_WIDTH-1:0];
            pc_ld   = 1'b1;
            state_d = S_FETCH;
          end else begin  // MAR <- Z (target is in mem[Z])
            mar_in = z_addr;
            mar_ld = 1'b1;
          end
          3: ;  // memory reads
          4: begin  // PC <- mem[Z]
            pc_in   = mem_ptr;
            pc_ld   = 1'b1;
            state_d = S_FETCH;
          end
          default: state_d = S_HALT;
        endcase
      end else if (ir_op == OP_JSR) begin
        case (step_q)
          0: begin  // MAR <- SP
            mar_in = sp_out;
            mar_ld = 1'b1;
          end
          1: begin  // mem[SP] <- PC, SP--, PC <- word 2
            data    = {{(DATA_WIDTH - ADDR_WIDTH) {1'b0}}, pc_out};
            we      = 1'b1;
            sp_dec  = 1'b1;
            pc_in   = ir_word2[ADDR_WIDTH-1:0];
            pc_ld   = 1'b1;
            state_d = S_FETCH;
          end
          default: state_d = S_HALT;
        endcase
      end else if (ir_op == OP_RTS) begin
        case (step_q)
          0: begin  // SP++, MAR <- SP + 1
            mar_in = sp_out + 1'b1;
            mar_ld = 1'b1;
            sp_inc = 1'b1;
          end
          1: ;  // memory reads
          2: begin  // PC <- mem[SP]
            pc_in   = mem_ptr;
            pc_ld   = 1'b1;
            state_d = S_FETCH;
          end
          default: state_d = S_HALT;
        endcase
      end else state_d = S_HALT;

      S_STOP:  // print every non-zero operand (X, then Y, then Z), then halt
      case (step_q)
        0:
        if (sel_field == 4'b0000) begin  // nothing to print: next operand
          step_d = 0;
          sel_d  = sel_q + 1'b1;
          if (sel_q == 2'd2) state_d = S_HALT;
        end else begin  // MAR <- operand
          mar_in = sel_addr;
          mar_ld = 1'b1;
        end
        1: ;  // memory reads
        2:
        if (sel_field[3]) begin  // indirect: MAR <- pointer
          mar_in = mem_ptr;
          mar_ld = 1'b1;
        end else begin  // direct: out <- mem
          out_d  = mem;
          step_d = 0;
          sel_d  = sel_q + 1'b1;
          if (sel_q == 2'd2) state_d = S_HALT;
        end
        3: ;  // memory reads
        4: begin  // out <- mem
          out_d  = mem;
          step_d = 0;
          sel_d  = sel_q + 1'b1;
          if (sel_q == 2'd2) state_d = S_HALT;
        end
        default: state_d = S_HALT;
      endcase
      //#endregion

      S_HALT: ;

      default: state_d = S_INIT;
    endcase
  end
  //#endregion

endmodule
