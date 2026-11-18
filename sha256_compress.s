# =====================================================================
#  SHA-256 compression ("Sha alg" section) -- RISC-V RV32I, RARS syntax
# =====================================================================
#  Contract with the other sections:
#    IN : the 16 message words W0..W15 already in registers (below),
#         ALREADY byte-swapped to big-endian values.
#         H0..H7 in memory at label H (initial values for block 1).
#    OUT: H0..H7 in memory updated for this block.
#  Call with `call sha_block` once per 64-byte block (section 4).
#  Clobbers every register except sp, gp, tp.
#
#  Register map
#    W0..W11  = s0..s11      W12..W15 = t3, t4, t5, t6   (rolling window)
#    a..h     = a0..a7       (start of every 8 rounds)
#    ra       = pointer into K   (saved on the stack, restored before ret)
#    t0,t1,t2 = scratch
# =====================================================================

        .globl sha_block
        .globl H

        .data
        .align 2
K:      .word 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5
        .word 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174
        .word 0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da
        .word 0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967
        .word 0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85
        .word 0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070
        .word 0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3
        .word 0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
K_end:
H:      .word 0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19

        .text
# ---------------------------------------------------------------------
# ROUND: one compression round.
#   T1 = h + S1(e) + Ch(e,f,g) + K[i] + W[i]      (built inside h)
#   T2 = S0(a) + Maj(a,b,c)
#   d  = d + T1          -> this register is the NEW e
#   h  = T1 + T2         -> this register is the NEW a
# Nothing is moved: next round just names the registers shifted by one.
# ---------------------------------------------------------------------
.macro ROUND %a, %b, %c, %d, %e, %f, %g, %h, %w
        # S1(e) = ROTR6 ^ ROTR11 ^ ROTR25
        srli t0, %e, 6
        slli t1, %e, 26
        or   t0, t0, t1
        srli t1, %e, 11
        slli t2, %e, 21
        or   t1, t1, t2
        xor  t0, t0, t1
        srli t1, %e, 25
        slli t2, %e, 7
        or   t1, t1, t2
        xor  t0, t0, t1
        add  %h, %h, t0          # h += S1(e)
        # Ch(e,f,g) = g ^ (e & (f ^ g))
        xor  t0, %f, %g
        and  t0, t0, %e
        xor  t0, t0, %g
        add  %h, %h, t0          # h += Ch
        lw   t0, 0(ra)
        addi ra, ra, 4
        add  %h, %h, t0          # h += K[i]
        add  %h, %h, %w          # h += W[i]      -> h == T1
        add  %d, %d, %h          # d = d + T1     (new e)
        # S0(a) = ROTR2 ^ ROTR13 ^ ROTR22
        srli t0, %a, 2
        slli t1, %a, 30
        or   t0, t0, t1
        srli t1, %a, 13
        slli t2, %a, 19
        or   t1, t1, t2
        xor  t0, t0, t1
        srli t1, %a, 22
        slli t2, %a, 10
        or   t1, t1, t2
        xor  t0, t0, t1
        add  %h, %h, t0          # h += S0(a)
        # Maj(a,b,c) = (a & b) | (c & (a | b))
        or   t0, %a, %b
        and  t0, t0, %c
        and  t1, %a, %b
        or   t0, t0, t1
        add  %h, %h, t0          # h = T1 + T2    (new a)
.end_macro

# ---------------------------------------------------------------------
# SCHED: overwrite W[j] with W[j+16] (rolling 16-register window)
#   W[i] = s1(W[i-2]) + W[i-7] + s0(W[i-15]) + W[i-16]
#   seen from slot j:  w = w + s0(w1) + w9 + s1(w14)
#   (w1 = slot j+1, w9 = slot j+9, w14 = slot j+14, all mod 16)
# ---------------------------------------------------------------------
.macro SCHED %w, %w1, %w9, %w14
        # s0(w1) = ROTR7 ^ ROTR18 ^ SHR3
        srli t0, %w1, 7
        slli t1, %w1, 25
        or   t0, t0, t1
        srli t1, %w1, 18
        slli t2, %w1, 14
        or   t1, t1, t2
        xor  t0, t0, t1
        srli t1, %w1, 3
        xor  t0, t0, t1
        add  %w, %w, t0
        # s1(w14) = ROTR17 ^ ROTR19 ^ SHR10
        srli t0, %w14, 17
        slli t1, %w14, 15
        or   t0, t0, t1
        srli t1, %w14, 19
        slli t2, %w14, 13
        or   t1, t1, t2
        xor  t0, t0, t1
        srli t1, %w14, 10
        xor  t0, t0, t1
        add  %w, %w, t0
        add  %w, %w, %w9
.end_macro

# =====================================================================
sha_block:
        addi sp, sp, -4            # save return address: ra is reused as K pointer
        sw   ra, 0(sp)
        # 3a. working variables a..h <- H0..H7
        la   t0, H
        lw   a0, 0(t0)
        lw   a1, 4(t0)
        lw   a2, 8(t0)
        lw   a3, 12(t0)
        lw   a4, 16(t0)
        lw   a5, 20(t0)
        lw   a6, 24(t0)
        lw   a7, 28(t0)
        la   ra, K                 # K pointer

sha_16rounds:                      # 3e. runs 4 times = 64 rounds
    # round 16k+0   (a..h = a0 a1 a2 a3 a4 a5 a6 a7,  W = s0)
    ROUND a0, a1, a2, a3, a4, a5, a6, a7, s0
    SCHED s0, s1, s9, t5
    # round 16k+1   (a..h = a7 a0 a1 a2 a3 a4 a5 a6,  W = s1)
    ROUND a7, a0, a1, a2, a3, a4, a5, a6, s1
    SCHED s1, s2, s10, t6
    # round 16k+2   (a..h = a6 a7 a0 a1 a2 a3 a4 a5,  W = s2)
    ROUND a6, a7, a0, a1, a2, a3, a4, a5, s2
    SCHED s2, s3, s11, s0
    # round 16k+3   (a..h = a5 a6 a7 a0 a1 a2 a3 a4,  W = s3)
    ROUND a5, a6, a7, a0, a1, a2, a3, a4, s3
    SCHED s3, s4, t3, s1
    # round 16k+4   (a..h = a4 a5 a6 a7 a0 a1 a2 a3,  W = s4)
    ROUND a4, a5, a6, a7, a0, a1, a2, a3, s4
    SCHED s4, s5, t4, s2
    # round 16k+5   (a..h = a3 a4 a5 a6 a7 a0 a1 a2,  W = s5)
    ROUND a3, a4, a5, a6, a7, a0, a1, a2, s5
    SCHED s5, s6, t5, s3
    # round 16k+6   (a..h = a2 a3 a4 a5 a6 a7 a0 a1,  W = s6)
    ROUND a2, a3, a4, a5, a6, a7, a0, a1, s6
    SCHED s6, s7, t6, s4
    # round 16k+7   (a..h = a1 a2 a3 a4 a5 a6 a7 a0,  W = s7)
    ROUND a1, a2, a3, a4, a5, a6, a7, a0, s7
    SCHED s7, s8, s0, s5
    # round 16k+8   (a..h = a0 a1 a2 a3 a4 a5 a6 a7,  W = s8)
    ROUND a0, a1, a2, a3, a4, a5, a6, a7, s8
    SCHED s8, s9, s1, s6
    # round 16k+9   (a..h = a7 a0 a1 a2 a3 a4 a5 a6,  W = s9)
    ROUND a7, a0, a1, a2, a3, a4, a5, a6, s9
    SCHED s9, s10, s2, s7
    # round 16k+10   (a..h = a6 a7 a0 a1 a2 a3 a4 a5,  W = s10)
    ROUND a6, a7, a0, a1, a2, a3, a4, a5, s10
    SCHED s10, s11, s3, s8
    # round 16k+11   (a..h = a5 a6 a7 a0 a1 a2 a3 a4,  W = s11)
    ROUND a5, a6, a7, a0, a1, a2, a3, a4, s11
    SCHED s11, t3, s4, s9
    # round 16k+12   (a..h = a4 a5 a6 a7 a0 a1 a2 a3,  W = t3)
    ROUND a4, a5, a6, a7, a0, a1, a2, a3, t3
    SCHED t3, t4, s5, s10
    # round 16k+13   (a..h = a3 a4 a5 a6 a7 a0 a1 a2,  W = t4)
    ROUND a3, a4, a5, a6, a7, a0, a1, a2, t4
    SCHED t4, t5, s6, s11
    # round 16k+14   (a..h = a2 a3 a4 a5 a6 a7 a0 a1,  W = t5)
    ROUND a2, a3, a4, a5, a6, a7, a0, a1, t5
    SCHED t5, t6, s7, t3
    # round 16k+15   (a..h = a1 a2 a3 a4 a5 a6 a7 a0,  W = t6)
    ROUND a1, a2, a3, a4, a5, a6, a7, a0, t6
    SCHED t6, s0, s8, t4

        la   t0, K_end
        bne  ra, t0, sha_16rounds  # stop when all 64 K's are used

        # final step: H[n] += working variable
        la   t0, H
        lw   t1, 0(t0)
        add  t1, t1, a0
        sw   t1, 0(t0)
        lw   t1, 4(t0)
        add  t1, t1, a1
        sw   t1, 4(t0)
        lw   t1, 8(t0)
        add  t1, t1, a2
        sw   t1, 8(t0)
        lw   t1, 12(t0)
        add  t1, t1, a3
        sw   t1, 12(t0)
        lw   t1, 16(t0)
        add  t1, t1, a4
        sw   t1, 16(t0)
        lw   t1, 20(t0)
        add  t1, t1, a5
        sw   t1, 20(t0)
        lw   t1, 24(t0)
        add  t1, t1, a6
        sw   t1, 24(t0)
        lw   t1, 28(t0)
        add  t1, t1, a7
        sw   t1, 28(t0)
        # H now holds the hash so far
        lw   ra, 0(sp)             # restore return address
        addi sp, sp, 4
        ret
