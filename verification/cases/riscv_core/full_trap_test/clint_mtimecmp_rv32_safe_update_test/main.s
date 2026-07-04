.option norvc

# clint_mtimecmp_rv32_safe_update_test
#
# Goal:
# 1) First fully disarm timer compare, then enable interrupts.
# 2) Under interrupts-enabled condition, use RV32 safe-update sequence:
#       hi = 0xFFFF_FFFF
#       lo = target_lo
#       hi = target_hi
# 3) There must be NO MTI during phase=1(update window).
# 4) Exactly one MTI after the timer is armed and reaches deadline.
#
# Register convention:
#   x20 : completion marker
#   x21 : trap_count
#   x22 : mcause snapshot
#   x23 : mepc snapshot
#   x24 : mip snapshot
#   x25 : target_lo
#   x26 : target_hi
#   x27 : poison / fail code
#   x28 : scratch
#   x29 : phase marker
#   x30 : signature / scratch
#   x31 : scratch

.section .text
.global main

main:
    addi x20, x0, 0                  # completion marker
    addi x21, x0, 0                  # trap_count
    addi x22, x0, 0                  # mcause snapshot
    addi x23, x0, 0                  # mepc snapshot
    addi x24, x0, 0                  # mip snapshot
    addi x25, x0, 0                  # target_lo
    addi x26, x0, 0                  # target_hi
    addi x27, x0, 0                  # poison
    addi x28, x0, 0
    addi x29, x0, 0                  # phase marker
    addi x30, x0, 0
    addi x31, x0, 0

    la   x31, trap_handler
    csrw mtvec, x31

    # ----------------------------------------------------------
    # Step 0: keep interrupts disabled first
    # ----------------------------------------------------------
    li   x31, (1 << 7)               # mie.MTIE
    csrc mie, x31
    li   x31, (1 << 3)               # mstatus.MIE
    csrc mstatus, x31

    # ----------------------------------------------------------
    # Step 1: fully disarm timer compare to 0xFFFF_FFFF_FFFF_FFFF
    # This avoids inheriting any stale pending timer condition.
    # ----------------------------------------------------------
    li   x30, 0x02004004             # mtimecmp high
    li   x31, -1
    sw   x31, 0(x30)

    li   x30, 0x02004000             # mtimecmp low
    sw   x31, 0(x30)

wait_mtip_clear:
    csrr x30, mip
    li   x31, (1 << 7)               # mip.MTIP
    and  x30, x30, x31
    bne  x30, x0, wait_mtip_clear

    # ----------------------------------------------------------
    # Step 2: now enable timer interrupt after source is quiet
    # ----------------------------------------------------------
    li   x31, (1 << 7)               # mie.MTIE
    csrs mie, x31
    li   x31, (1 << 3)               # mstatus.MIE
    csrs mstatus, x31

    # ----------------------------------------------------------
    # Step 3: read stable 64-bit mtime using hi-lo-hi on RV32
    # ----------------------------------------------------------
read_mtime_stable:
    li   x30, 0x0200BFFC             # mtime high
    lw   x26, 0(x30)
    li   x30, 0x0200BFF8             # mtime low
    lw   x25, 0(x30)
    li   x30, 0x0200BFFC             # mtime high
    lw   x28, 0(x30)
    bne  x26, x28, read_mtime_stable

    # target = now + 1000 cycles
    addi x25, x25, 1000
    sltu x31, x25, x28               # carry from low add
    add  x26, x26, x31               # target_hi = now_hi + carry

    # ----------------------------------------------------------
    # Step 4: phase=1 means "safe-update in progress"
    # If any MTI happens here, that is considered test failure.
    # ----------------------------------------------------------
    addi x29, x0, 1

    # RV32 safe-update sequence:
    #   hi <- 0xFFFF_FFFF
    #   lo <- target_lo
    #   hi <- target_hi
    li   x30, 0x02004004             # mtimecmp high
    li   x31, -1
    sw   x31, 0(x30)

    li   x30, 0x02004000             # mtimecmp low
    sw   x25, 0(x30)

    li   x30, 0x02004004             # mtimecmp high
    sw   x26, 0(x30)

    # armed
    addi x29, x0, 2

wait_mti:
    li   x31, 1
    blt  x21, x31, wait_mti          # x21 < 1 : keep waiting
    bne  x21, x31, fail              # x21 > 1 : unexpected retrap

done_check:
    li   x31, 0
    bne  x27, x31, fail

    li   x31, 0x80000007
    bne  x22, x31, fail

    li   x30, 0x17                   # signature
    addi x20, x0, 0x5A5

done:
    j done

# ==============================================================
# trap_handler
# ==============================================================

trap_handler:
    addi x21, x21, 1
    csrr x22, mcause
    csrr x23, mepc
    csrr x24, mip

    li   x31, 0x80000007             # machine timer interrupt
    bne  x22, x31, trap_fail

    # If interrupt happens during update window, mark poison.
    li   x31, 1
    bne  x29, x31, disarm_timer
    li   x27, 0xBAD4

disarm_timer:
    # Push timer far away BEFORE mret to avoid immediate retrap.
    li   x30, 0x02004004             # mtimecmp high
    li   x31, -1
    sw   x31, 0(x30)

    li   x30, 0x02004000             # mtimecmp low
    sw   x31, 0(x30)

wait_mtip_drop_in_handler:
    csrr x30, mip
    li   x31, (1 << 7)
    and  x30, x30, x31
    bne  x30, x0, wait_mtip_drop_in_handler

    mret

trap_fail:
    li   x27, 0xDEAD
    addi x20, x0, 0x5A5
    j done

fail:
    li   x27, 0xD00D
    addi x20, x0, 0x5A5
    j done