`include "defines.v"

module rvc_decompress (
    input  wire [15:0] instr_c,
    output reg  [31:0] instr_32,
    output reg         illegal_c
);

    localparam [6:0] OPCODE_OP_IMM   = 7'b0010011;
    localparam [6:0] OPCODE_OP       = 7'b0110011;
    localparam [6:0] OPCODE_LUI      = 7'b0110111;
    localparam [6:0] OPCODE_JAL      = 7'b1101111;
    localparam [6:0] OPCODE_JALR     = 7'b1100111;
    localparam [6:0] OPCODE_BRANCH   = 7'b1100011;
    localparam [6:0] OPCODE_LOAD     = 7'b0000011;
    localparam [6:0] OPCODE_STORE    = 7'b0100011;
    localparam [6:0] OPCODE_LOAD_FP  = 7'b0000111;
    localparam [6:0] OPCODE_STORE_FP = 7'b0100111;
    localparam [6:0] OPCODE_SYSTEM   = 7'b1110011;

    localparam [4:0] X0 = 5'd0;
    localparam [4:0] X1 = 5'd1;
    localparam [4:0] X2 = 5'd2;

    function [31:0] enc_i;
        input [11:0] imm;
        input [4:0]  rs1;
        input [2:0]  funct3;
        input [4:0]  rd;
        input [6:0]  opcode;
        begin
            enc_i = {imm, rs1, funct3, rd, opcode};
        end
    endfunction

    function [31:0] enc_s;
        input [11:0] imm;
        input [4:0]  rs2;
        input [4:0]  rs1;
        input [2:0]  funct3;
        input [6:0]  opcode;
        begin
            enc_s = {imm[11:5], rs2, rs1, funct3, imm[4:0], opcode};
        end
    endfunction

    function [31:0] enc_u;
        input [19:0] imm;
        input [4:0]  rd;
        input [6:0]  opcode;
        begin
            enc_u = {imm, rd, opcode};
        end
    endfunction

    function [31:0] enc_b;
        input [12:0] imm;
        input [4:0]  rs2;
        input [4:0]  rs1;
        input [2:0]  funct3;
        input [6:0]  opcode;
        begin
            enc_b = {imm[12], imm[10:5], rs2, rs1, funct3, imm[4:1], imm[11], opcode};
        end
    endfunction

    function [31:0] enc_j;
        input [20:0] imm;
        input [4:0]  rd;
        begin
            enc_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd, OPCODE_JAL};
        end
    endfunction

    function [31:0] enc_r;
        input [6:0] funct7;
        input [4:0] rs2;
        input [4:0] rs1;
        input [2:0] funct3;
        input [4:0] rd;
        input [6:0] opcode;
        begin
            enc_r = {funct7, rs2, rs1, funct3, rd, opcode};
        end
    endfunction

    wire [1:0] quadrant = instr_c[1:0];
    wire [2:0] funct3 = instr_c[15:13];
    wire [4:0] rd_rs1 = instr_c[11:7];
    wire [4:0] rs2 = instr_c[6:2];
    wire [4:0] rvc_rs1p = {2'b01, instr_c[9:7]};
    wire [4:0] rvc_rs2p = {2'b01, instr_c[4:2]};
    wire [4:0] rvc_rdp  = {2'b01, instr_c[4:2]};

    wire [9:0] imm_addi4spn = {instr_c[10:7], instr_c[12:11], instr_c[5], instr_c[6], 2'b00};
    wire [11:0] imm_addi = {{6{instr_c[12]}}, instr_c[12], instr_c[6:2]};
    wire [9:0] imm_addi16sp = {instr_c[12], instr_c[4:3], instr_c[5], instr_c[2], instr_c[6], 4'b0000};
    wire [19:0] imm_lui = {{14{instr_c[12]}}, instr_c[12], instr_c[6:2]};
    wire [6:0] imm_lw = {instr_c[5], instr_c[12:10], instr_c[6], 2'b00};
    wire [7:0] imm_lwsp = {instr_c[3:2], instr_c[12], instr_c[6:4], 2'b00};
    wire [7:0] imm_swsp = {instr_c[8:7], instr_c[12:9], 2'b00};
    wire [11:0] imm_j = {instr_c[12], instr_c[8], instr_c[10:9], instr_c[6], instr_c[7], instr_c[2], instr_c[11], instr_c[5:3], 1'b0};
    wire [8:0] imm_b = {instr_c[12], instr_c[6:5], instr_c[2], instr_c[11:10], instr_c[4:3], 1'b0};

    always @(*) begin
        instr_32 = 32'h0000_0013;
        illegal_c = 1'b1;

        case (quadrant)
            2'b00: begin
                case (funct3)
                    3'b000: begin
                        if (imm_addi4spn != 10'b0) begin
                            instr_32 = enc_i({2'b00, imm_addi4spn}, X2, 3'b000, rvc_rdp, OPCODE_OP_IMM);
                            illegal_c = 1'b0;
                        end
                    end
                    3'b001: begin
                        // D extension c.fld; unsupported in RV32IMFC.
                        illegal_c = 1'b1;
                    end
                    3'b010: begin
                        instr_32 = enc_i({5'b0, imm_lw}, rvc_rs1p, 3'b010, rvc_rdp, OPCODE_LOAD);
                        illegal_c = 1'b0;
                    end
                    3'b011: begin
                        // RV32FC c.flw.
                        instr_32 = enc_i({5'b0, imm_lw}, rvc_rs1p, 3'b010, rvc_rdp, OPCODE_LOAD_FP);
                        illegal_c = 1'b0;
                    end
                    3'b100: begin
                        illegal_c = 1'b1;
                    end
                    3'b101: begin
                        // D extension c.fsd; unsupported in RV32IMFC.
                        illegal_c = 1'b1;
                    end
                    3'b110: begin
                        instr_32 = enc_s({5'b0, imm_lw}, rvc_rs2p, rvc_rs1p, 3'b010, OPCODE_STORE);
                        illegal_c = 1'b0;
                    end
                    3'b111: begin
                        // RV32FC c.fsw.
                        instr_32 = enc_s({5'b0, imm_lw}, rvc_rs2p, rvc_rs1p, 3'b010, OPCODE_STORE_FP);
                        illegal_c = 1'b0;
                    end
                    default: begin
                        illegal_c = 1'b1;
                    end
                endcase
            end

            2'b01: begin
                case (funct3)
                    3'b000: begin
                        // c.nop is addi x0, x0, 0. c.addi rd, imm is also legal.
                        instr_32 = enc_i(imm_addi, rd_rs1, 3'b000, rd_rs1, OPCODE_OP_IMM);
                        illegal_c = 1'b0;
                    end
                    3'b001: begin
                        instr_32 = enc_j({{9{imm_j[11]}}, imm_j}, X1);
                        illegal_c = 1'b0;
                    end
                    3'b010: begin
                        instr_32 = enc_i(imm_addi, X0, 3'b000, rd_rs1, OPCODE_OP_IMM);
                        illegal_c = 1'b0;
                    end
                    3'b011: begin
                        if (rd_rs1 == X2) begin
                            if (imm_addi16sp != 10'b0) begin
                                instr_32 = enc_i({{2{imm_addi16sp[9]}}, imm_addi16sp}, X2, 3'b000, X2, OPCODE_OP_IMM);
                                illegal_c = 1'b0;
                            end
                        end else if (rd_rs1 != X0) begin
                            if (imm_lui != 20'b0) begin
                                instr_32 = enc_u(imm_lui, rd_rs1, OPCODE_LUI);
                                illegal_c = 1'b0;
                            end
                        end
                    end
                    3'b100: begin
                        case (instr_c[11:10])
                            2'b00: begin
                                if (instr_c[12] == 1'b0) begin
                                    instr_32 = enc_i({7'b0000000, instr_c[6:2]}, rvc_rs1p, 3'b101, rvc_rs1p, OPCODE_OP_IMM);
                                    illegal_c = 1'b0;
                                end
                            end
                            2'b01: begin
                                if (instr_c[12] == 1'b0) begin
                                    instr_32 = enc_i({7'b0100000, instr_c[6:2]}, rvc_rs1p, 3'b101, rvc_rs1p, OPCODE_OP_IMM);
                                    illegal_c = 1'b0;
                                end
                            end
                            2'b10: begin
                                instr_32 = enc_i(imm_addi, rvc_rs1p, 3'b111, rvc_rs1p, OPCODE_OP_IMM);
                                illegal_c = 1'b0;
                            end
                            2'b11: begin
                                if (instr_c[12] == 1'b0) begin
                                    case (instr_c[6:5])
                                        2'b00: begin
                                            instr_32 = enc_r(7'b0100000, rvc_rs2p, rvc_rs1p, 3'b000, rvc_rs1p, OPCODE_OP);
                                            illegal_c = 1'b0;
                                        end
                                        2'b01: begin
                                            instr_32 = enc_r(7'b0000000, rvc_rs2p, rvc_rs1p, 3'b100, rvc_rs1p, OPCODE_OP);
                                            illegal_c = 1'b0;
                                        end
                                        2'b10: begin
                                            instr_32 = enc_r(7'b0000000, rvc_rs2p, rvc_rs1p, 3'b110, rvc_rs1p, OPCODE_OP);
                                            illegal_c = 1'b0;
                                        end
                                        2'b11: begin
                                            instr_32 = enc_r(7'b0000000, rvc_rs2p, rvc_rs1p, 3'b111, rvc_rs1p, OPCODE_OP);
                                            illegal_c = 1'b0;
                                        end
                                        default: begin
                                            illegal_c = 1'b1;
                                        end
                                    endcase
                                end
                            end
                            default: begin
                                illegal_c = 1'b1;
                            end
                        endcase
                    end
                    3'b101: begin
                        instr_32 = enc_j({{9{imm_j[11]}}, imm_j}, X0);
                        illegal_c = 1'b0;
                    end
                    3'b110: begin
                        instr_32 = enc_b({{4{imm_b[8]}}, imm_b}, X0, rvc_rs1p, 3'b000, OPCODE_BRANCH);
                        illegal_c = 1'b0;
                    end
                    3'b111: begin
                        instr_32 = enc_b({{4{imm_b[8]}}, imm_b}, X0, rvc_rs1p, 3'b001, OPCODE_BRANCH);
                        illegal_c = 1'b0;
                    end
                    default: begin
                        illegal_c = 1'b1;
                    end
                endcase
            end

            2'b10: begin
                case (funct3)
                    3'b000: begin
                        if (instr_c[12] == 1'b0) begin
                            instr_32 = enc_i({7'b0000000, instr_c[6:2]}, rd_rs1, 3'b001, rd_rs1, OPCODE_OP_IMM);
                            illegal_c = 1'b0;
                        end
                    end
                    3'b001: begin
                        // RV64C c.fldsp / RV128C c.lqsp; unsupported here.
                        illegal_c = 1'b1;
                    end
                    3'b010: begin
                        if (rd_rs1 != X0) begin
                            instr_32 = enc_i({4'b0, imm_lwsp}, X2, 3'b010, rd_rs1, OPCODE_LOAD);
                            illegal_c = 1'b0;
                        end
                    end
                    3'b011: begin
                        // RV32FC c.flwsp.
                        instr_32 = enc_i({4'b0, imm_lwsp}, X2, 3'b010, rd_rs1, OPCODE_LOAD_FP);
                        illegal_c = 1'b0;
                    end
                    3'b100: begin
                        if (instr_c[12] == 1'b0) begin
                            if (rs2 == X0) begin
                                if (rd_rs1 != X0) begin
                                    instr_32 = enc_i(12'h000, rd_rs1, 3'b000, X0, OPCODE_JALR);
                                    illegal_c = 1'b0;
                                end
                            end else begin
                                instr_32 = enc_r(7'b0000000, rs2, X0, 3'b000, rd_rs1, OPCODE_OP);
                                illegal_c = 1'b0;
                            end
                        end else begin
                            if (rs2 == X0) begin
                                if (rd_rs1 == X0) begin
                                    instr_32 = 32'h0010_0073;
                                    illegal_c = 1'b0;
                                end else begin
                                    instr_32 = enc_i(12'h000, rd_rs1, 3'b000, X1, OPCODE_JALR);
                                    illegal_c = 1'b0;
                                end
                            end else begin
                                instr_32 = enc_r(7'b0000000, rs2, rd_rs1, 3'b000, rd_rs1, OPCODE_OP);
                                illegal_c = 1'b0;
                            end
                        end
                    end
                    3'b101: begin
                        // RV64C c.fsdsp / RV128C c.sqsp; unsupported here.
                        illegal_c = 1'b1;
                    end
                    3'b110: begin
                        instr_32 = enc_s({4'b0, imm_swsp}, rs2, X2, 3'b010, OPCODE_STORE);
                        illegal_c = 1'b0;
                    end
                    3'b111: begin
                        // RV32FC c.fswsp.
                        instr_32 = enc_s({4'b0, imm_swsp}, rs2, X2, 3'b010, OPCODE_STORE_FP);
                        illegal_c = 1'b0;
                    end
                    default: begin
                        illegal_c = 1'b1;
                    end
                endcase
            end

            default: begin
                illegal_c = 1'b1;
            end
        endcase
    end

endmodule
