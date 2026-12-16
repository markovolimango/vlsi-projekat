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
  localparam OP_IN    = 4'b0111;
  localparam OP_OUT   = 4'b1000;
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
  localparam S_OP_Y   = 4'd3;  // Y's value -> A
  localparam S_OP_Z   = 4'd4;  // Z's value -> MDR
  localparam S_OP_X   = 4'd5;  // X's address -> MAR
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
          ir_ld   = 1'b1;
          state_d = S_DECODE;
        end
        default: state_d = S_HALT;
      endcase

      S_DECODE:
      case (ir_op)
        OP_MOV: state_d = (ir_z == 4'b0000) ? S_OP_Y : S_HALT;
        OP_ADD, OP_SUB, OP_MUL: state_d = S_OP_Y;
        OP_IN, OP_OUT: state_d = S_OP_X;
        OP_STOP: begin
          sel_d   = 2'd0;
          state_d = S_STOP;
        end
        default: state_d = S_HALT;
      endcase
      //#endregion

      //#region FSM/operands
      S_OP_Y:
      case (step_q)
        0: begin  // MAR <- Y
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
          state_d = (ir_op == OP_MOV) ? S_OP_X : S_OP_Z;
        end
        3: ;  // memory reads
        4: begin  // A <- mem
          a_ld    = 1'b1;
          state_d = (ir_op == OP_MOV) ? S_OP_X : S_OP_Z;
        end
        default: state_d = S_HALT;
      endcase

      S_OP_Z:
      case (step_q)
        0: begin  // MAR <- Z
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
          state_d = S_OP_X;
        end
        3: ;  // memory reads
        4: begin  // MDR <- mem
          mdr_ld  = 1'b1;
          state_d = S_OP_X;
        end
        default: state_d = S_HALT;
      endcase

      S_OP_X:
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
      case (ir_op)
        OP_MOV: begin  // mem[X] <- A
          we = 1'b1;
          state_d = S_FETCH;
        end
        OP_ADD, OP_SUB, OP_MUL: begin  // mem[X] <- A op MDR
          case (ir_op)
            OP_ADD:  alu_oc = ALU_ADD;
            OP_SUB:  alu_oc = ALU_SUB;
            default: alu_oc = ALU_MUL;
          endcase
          data = alu_f;
          we = 1'b1;
          state_d = S_FETCH;
        end
        OP_IN: begin  // mem[X] <- in
          data = in;
          we = 1'b1;
          state_d = S_FETCH;
        end
        OP_OUT:
        case (step_q)
          0: ;  // memory reads mem[X]
          1: begin  // out <- mem
            out_d   = mem;
            state_d = S_FETCH;
          end
          default: state_d = S_HALT;
        endcase
        default: state_d = S_HALT;
      endcase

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
