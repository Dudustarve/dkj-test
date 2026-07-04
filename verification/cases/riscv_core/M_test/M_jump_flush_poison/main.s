.option norvc
.global main
main:

# ==============================================================
# M_jump_flush_poison: Pipeline Flush Verification with Jump
#
# Bug targets:
#   - Pipeline flush failure on JAL/JALR
#   - Instructions in shadow of jump erroneously executed (Poison)
#   - M-extension writeback occurring after a kill signal
#   - Memory stores committing from a flushed path
#
# Description:
#   Executes Jumps (JAL, JALR) over M-extension instructions to ensure they are
#   successfully killed/flushed and do not modify architectural state (Registers/Memory).
#   This stresses the interaction between the Branch Unit and the Multiplier/Divider.
# ==============================================================

# Initialize check registers
addi x31, x0, 0              # x31 = 0 (Poison trap for JAL)
addi x30, x0, 0              # x30 = 0 (Poison trap for JALR DIV)
addi x29, x0, 0              # x29 = 0 (Poison trap for JALR REM)
addi x10, x0, 0              # x10 = 0 (Data for clearing memory)

# Clear memory locations involved in testing
sw   x10, 20(x0)             # Clear memory at address 20
sw   x10, 24(x0)             # Clear memory at address 24

# Setup operands for M instructions
addi x2,  x0, 8              # x2 = 8
addi x3,  x0, 3              # x3 = 3

# ---- Test 1: JAL Flush ----
# Jump over a MUL and a Store.
jal  x1, jal_target          # Jump to label 'jal_target'
# [POISON ZONE START]
mul  x31, x2, x3             # POISON: Should NOT execute. Result would be 24.
sw   x2, 20(x0)              # POISON: Should NOT execute. Memory[20] should stay 0.
# [POISON ZONE END]

jal_target:
# ---- Test 2: JALR Flush ----
addi x5, x0, 0x22            # Reference execution marker (x5=0x22)
auipc x6, 0                  # Get current PC
addi x6, x6, 24              # Calculate target: PC + 24 points to 'after_jalr'
                             # Skips exactly 3 instructions (4 bytes each -> 12 bytes + AUIPC/ADDI/JALR overhead)
                             # Adjusted to correctly skip the 'sw x3, 24(x0)' instruction.
jalr x0, x6, 0               # Jump to computed address!

# [POISON ZONE START]
div  x30, x2, x3             # POISON: Should NOT execute.
rem  x29, x2, x3             # POISON: Should NOT execute.
sw   x3, 24(x0)              # POISON: Should NOT execute. Memory[24] should stay 0.
# [POISON ZONE END]

after_jalr:
addi x7, x0, 0x33            # Reference execution marker (x7=0x33)

# ---- Completion ----
addi x20, x0, 0x5A5          # Magic value to signal test completion

exit:
