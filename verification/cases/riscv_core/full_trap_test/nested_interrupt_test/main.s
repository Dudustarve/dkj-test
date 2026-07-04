.option norvc

# nested_interrupt_test
#
# Goal:
# 1) First take MTI.
# 2) In first-level MTI handler, re-enable global MIE to allow nesting.
# 3) Then take higher-priority MEI while still inside first-level handler.
# 4) Verify nested order and return-to-main correctness.
#
# Key fix:
# - For level-triggered external interrupt, DO NOT complete before source deassert.
# - In second-level handler:
#     claim -> notify TB to deassert source -> wait mip.MEIP drop -> complete -> mret
#
# Register convention:
#   x20 : completion marker
#   x21 : trap_count
#   x22 : first mcause   (expect MTI)
#   x23 : second mcause  (expect MEI)
#   x24 : outer mepc backup
#   x25 : nested mepc snapshot
#   x26 : PLIC claim_id
#   x27 : poison / fail code
#   x28 : TB ready marker
#   x29 : phase marker
#   x30 : signature / scratch
#   x31 : scratch

.section .text
.global main

main:
    addi x20, x0, 0                  # completion marker
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # first cause
    addi x23, x0, 0                  # second cause
    addi x24, x0, 0                  # outer mepc backup
    addi x25, x0, 0                  # nested mepc snapshot
    addi x26, x0, 0                  # claim_id
    addi x27, x0, 0                  # poison
    addi x28, x0, 0                  # tb_ready
    addi x29, x0, 0                  # phase marker
    addi x30, x0, 0
    addi x31, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    # ----------------------------------------------------------
    # PLIC setup: source1 priority=3, enable source1, threshold=0
    # ----------------------------------------------------------
    li   x31, 0x0C000004             # source1 priority
    li   x30, 3
    sw   x30, 0(x31)

    li   x31, 0x0C002000             # enable bits for sources 1..31
    li   x30, 0x2                    # enable source1
    sw   x30, 0(x31)

    li   x31, 0x0C200000             # threshold
    sw   x0, 0(x31)                  # threshold = 0

    # ----------------------------------------------------------
    # Enable MTIE + MEIE, and global MIE
    # ----------------------------------------------------------
    li   x31, ((1 << 7) | (1 << 11)) # mie.MTIE | mie.MEIE
    csrs mie, x31

    li   x31, (1 << 3)               # mstatus.MIE
    csrs mstatus, x31

    # Tell TB to assert MTI first
    addi x28, x0, 1

wait_done:
    li   x31, 2
    blt  x21, x31, wait_done         # still waiting for nested MEI
    bne  x21, x31, fail              # if >2, something went wrong

check:
    li   x31, 0x80000007
    bne  x22, x31, fail              # first must be MTI

    li   x31, 0x8000000B
    bne  x23, x31, fail              # second must be MEI

    li   x31, 1
    bne  x26, x31, fail              # claim_id must be source1

    li   x31, 3
    bne  x29, x31, fail              # should have reached phase 3

    addi x30, x0, 0x16               # signature
    addi x20, x0, 0x5A5

done:
    j done

# ==============================================================
# trap_handler
# ==============================================================

trap_handler:
    addi x21, x21, 1
    csrr x30, mcause

    li   x31, 1
    beq  x21, x31, first_level

    li   x31, 2
    beq  x21, x31, second_level

    j    trap_fail

# --------------------------------------------------------------
# First-level interrupt: must be MTI
# --------------------------------------------------------------
first_level:
    li   x31, 0x80000007
    bne  x30, x31, trap_fail

    addi x22, x30, 0
    csrr x24, mepc                   # save outer mepc explicitly

    # Stop repeated MTI while inside handler
    li   x31, (1 << 7)               # mie.MTIE
    csrc mie, x31

    # Phase 1: tell TB we are in first-level handler
    addi x29, x0, 1

    # Re-enable global MIE to allow nesting
    li   x31, (1 << 3)               # mstatus.MIE
    csrs mstatus, x31

    # Phase 2: tell TB to assert nested external interrupt
    addi x29, x0, 2

wait_nested:
    li   x31, 2
    blt  x21, x31, wait_nested
    bne  x21, x31, trap_fail         # if a third trap sneaks in, fail directly

    # Nested trap overwrote mepc CSR; restore outer mepc before returning
    csrw mepc, x24
    mret

# --------------------------------------------------------------
# Second-level interrupt: must be MEI
# --------------------------------------------------------------
second_level:
    li   x31, 0x8000000B
    bne  x30, x31, trap_fail

    addi x23, x30, 0
    csrr x25, mepc

    # Claim source1
    li   x31, 0x0C200004             # claim/complete
    lw   x26, 0(x31)

    li   x30, 1
    bne  x26, x30, trap_fail         # must claim source1

    # ----------------------------------------------------------
    # Critical ordering fix:
    # 1) ask TB to deassert ext_irq source1
    # 2) wait until mip.MEIP drops
    # 3) only then complete
    # This avoids: complete while source is still high -> re-pend
    # ----------------------------------------------------------
    addi x29, x0, 3                  # TB: release source1 now

wait_meip_drop:
    csrr x31, mip
    li   x30, (1 << 11)              # mip.MEIP
    and  x31, x31, x30
    bne  x31, x0, wait_meip_drop

    li   x31, 0x0C200004
    sw   x26, 0(x31)                 # complete after source deassert is visible

    mret

trap_fail:
    li   x27, 0xD016
    addi x20, x0, 0x5A5
    j    done

fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j    done