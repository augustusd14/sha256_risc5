
.text

sha256algorithm:
    la t0, K
    la t2, H
   # load initial hash values
    lw s8, 0(t2)
    lw s9, 4(t2)
    lw s10, 8(t2)
    lw s11, 12(t2)
    lw t3, 16(t2)
    lw t4, 20(t2)
    lw t5, 24(t2)
    lw t6, 28(t2)
    
    #temporary storage for round counter, sigma1/sigma0
    addi sp, sp, -16

    # Round counter starts at 0
    sw zero, 0(sp)

sha256_loop:
    # temp1 = h + K[i] + W[i]

    lw t1, 0(t0)
    add t6, t6, t1
    add t6, t6, a0

    # Sigma1(e) = rightrotate6(e)
    # XOR Rightrotate11(e) XOR rightrotate25(e)

    # right rotate 6
    srli t1, t3, 6
    slli t2, t3, 26
    or t1, t1, t2
    xor t2, t2, t2

    sw t1, 4(sp)

    # right rotate 11
    srli t1, t3, 11
    slli t2, t3, 21
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2
    sw t1, 4(sp)

    # right rotate 25
    srli t1, t3, 25
    slli t2, t3, 7
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2

    # Add Sigma1 to temp1
    add t6, t6, t1

 
    # Ch(e,f,g) = (e & f) ^ (~e & g)
  

    and t1, t3, t4
    not t2, t3
    and t2, t2, t5
    xor t1, t1, t2

    add t6, t6, t1

    # temp1 in t6

    # Sigma0(a) = rightrotate2(a)
    # XOR rightroate13(a) XOR right rotate 22(a)
 

    #right rotate 2
    srli t1, s8, 2
    slli t2, s8, 30
    or t1, t1, t2
    sw t1, 4(sp)

    # right rotate 13
    srli t1, s8, 13
    slli t2, s8, 19
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2
    sw t1, 4(sp)

    # right rotate 22
    srli t1, s8, 22
    slli t2, s8, 10
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2
    sw t1, 4(sp)

   
    # Maj(a,b,c) = (a & b)
    # XOR (a & c) XOR (b & c)

    and t1, s8, s9
    and t2, s8, s10
    xor t1, t1, t2

    and t2, s9, s10
    xor t1, t1, t2

    # temp2 = Sigma0(a) + Maj(a,b,c)

    lw t2, 4(sp)
    add t1, t1, t2

    # t1 = temp2
    # t6 = temp1

 
    # Updating working variables
    add t2, t6, t1      # new a
    add t1, s11, t6     # new e

    mv t6, t5           # h = g
    mv t5, t4           # g = f
    mv t4, t3           # f = e
    mv t3, t1           # e = d + temp1

    mv s11, s10         # d = c
    mv s10, s9          # c = b
    mv s9, s8           # b = a
    mv s8, t2           # a = temp1 + temp2

    # Generatign next message word
    # W16 = W0 + sigma0(W1) + W9 + sigma1(W14)
  
    # sigma0(W1)= right rotate 7 ^ right rotate 18 ^ right shift unsigned by 3

    srli t1, a1, 7
    slli t2, a1, 25
    or t1, t1, t2
    sw t1, 4(sp)

    srli t1, a1, 18
    slli t2, a1, 14
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2

    srli t2, a1, 3
    xor t1, t1, t2

    # store sigma0
    sw t1, 8(sp)

    # sigma1(W14)= right rotate 17 ^ right rotate 19 ^ unsiged shift right 10

    srli t1, s6, 17
    slli t2, s6, 15
    or t1, t1, t2
    sw t1, 4(sp)

    srli t1, s6, 19
    slli t2, s6, 13
    or t1, t1, t2

    lw t2, 4(sp)
    xor t1, t1, t2

    srli t2, s6, 10
    xor t1, t1, t2

    # Calculate W16 = W0 + sigma0(W1) + W9 + sigma1(W14)

    lw t2, 8(sp)
    add t1, t1, t2
    add t1, t1, a0
    add t1, t1, s1

    # t1 contains the new message word


   
    # Shift message schedule registers
    mv a0, a1
    mv a1, a2
    mv a2, a3
    mv a3, a4
    mv a4, a5
    mv a5, a6
    mv a6, a7
    mv a7, s0
    mv s0, s1
    mv s1, s2
    mv s2, s3
    mv s3, s4
    mv s4, s5
    mv s5, s6
    mv s6, s7
    mv s7, t1

    # Advance K pointer
    addi t0, t0, 4

    # Increment round counter
    lw t1, 0(sp)
    addi t1, t1, 1
    sw t1, 0(sp)

    li t2, 64
    blt t1, t2, sha256_loop #jumps back to the loop for next round. No pass if last round executed

 
    # Add initial hash values and store new hash
    la t2, H
    lw t1, 0(t2)
    add s8, s8, t1
    sw s8, 0(t2)

    lw t1, 4(t2)
    add s9, s9, t1
    sw s9, 4(t2)

    lw t1, 8(t2)
    add s10, s10, t1
    sw s10, 8(t2)

    lw t1, 12(t2)
    add s11, s11, t1
    sw s11, 12(t2)

    lw t1, 16(t2)
    add t3, t3, t1
    sw t3, 16(t2)

    lw t1, 20(t2)
    add t4, t4, t1
    sw t4, 20(t2)
    

    lw t1, 24(t2)
    add t5, t5, t1
    sw t5, 24(t2)

    lw t1, 28(t2)
    add t6, t6, t1
    sw t6, 28(t2)

    # Restoring stack pointer
    addi sp, sp, 16

    ret
