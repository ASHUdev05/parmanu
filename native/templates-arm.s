// Each line implements a shared emitter operation identified by its x64 encoding.
// x28 is the value stack, x29 the frame. Literal loads skip inline operands.
.text
str x0,[x28,#-8]! // 50
str x2,[x28,#-8]! // 52
ldr w0,8; b 8 // B8
ldr w2,8; b 8 // BA
ldr w10,8; b 8 // 41BA
ldr x14,[x28],#8; br x14 // C3
adr x14,12; str x14,[x28,#-8]! // E8
b.vc 8 // 0F80
b.vs 8 // 0F81
b.lo 8 // 0F83
b.ne 8 // 0F84
b.eq 8 // 0F85
b.lt 8 // 0F8D
b.le 8 // 0F8F
cset x0,mi // 0F92C00F9BC120C8
cset x0,ge // 0F93C0
cset x0,eq // 0F94C0
cset x0,eq // 0F94C00F9BC120C8
cset x0,ne // 0F95C0
cset x0,ne // 0F95C00F9AC108C8
cset x0,ls // 0F96C00F9BC120C8
cset x0,gt // 0F97C0
cset x0,lt // 0F9CC0
cset x0,ge // 0F9DC0
cset x0,le // 0F9EC0
cset x0,gt // 0F9FC0
uxtb w0,w0 // 0FB6C0
mov x0,xzr // 31C0
mov x0,xzr; mov x2,xzr // 31C031D2
ldr x10,[x28],#8; ldr x2,[x28],#8; ldr x0,[x28],#8 // 415A5A58
mov x10,xzr // 4531D2
mov x10,xzr; mov x28,x29; ldr x29,[x28],#8; ldr x14,[x28],#8; br x14 // 4531D2C9C3
ldrsw x12,20; ldr x13,[x29,x12]; adds x13,x13,x0; str x13,[x29,x12]; b 8 // 480185
adds x0,x0,x1 // 4801C8
smulh x12,x0,x1; mul x0,x0,x1; cmp x12,x0,asr #63; cset x12,ne; lsl x12,x12,#28; msr nzcv,x12 // 480FAFC1
eor x0,x0,#0x8000000000000000 // 480FBAF83F
subs x0,x0,x1 // 4829C8
cmp x0,x1 // 4839C8
ldrsw x12,16; ldr x13,[x29,x12]; cmp x0,x13; b 8 // 483B85
ldrsw x12,12; cmp x0,x12; b 8 // 483D
ldrsw x12,12; add x28,x28,x12; b 8 // 4881C4
ldr x13,[x0]; ldr w12,12; cmp x13,x12; b 8 // 488338
ldrsw x12,24; ldr w13,24; ldr x14,[x29,x12]; adds x14,x14,x13; str x14,[x29,x12]; b 12 // 488385
eor x0,x0,#1 // 4883F001
ldr w12,12; cmp x0,x12; b 8 // 4883F8
cmn x0,#1 // 4883F8FF
cmn x1,#1 // 4883F9FF
cmp x0,#0 // 4885C0
cmp x1,#0 // 4885C9
cmp x2,#0 // 4885D2
str x0,[x1] // 488901
add x12,x1,x0,lsl #3; str x2,[x12,#8] // 488954C108
ldrsw x12,12; str x0,[x1,x12]; b 8 // 488981
ldrsw x12,12; str x0,[x29,x12]; b 8 // 488985
ldrsw x12,12; str x2,[x29,x12]; b 8 // 488995
ldrsw x12,12; str x28,[x29,x12]; b 8 // 4889A5
mov x1,x0; ldr x0,[x28],#8 // 4889C158
fmov d1,x0; ldr d0,[x28],#8 // 4889C15866480F6EC066480F6EC9
negs x2,x0 // 4889C248F7DA
mov x2,x0; ldr x0,[x28],#8 // 4889C258
mov x0,x1 // 4889C8
mov x0,x2 // 4889D0
ldr x0,[x0] // 488B00
ldr x0,[x0]; str x0,[x28,#-8]! // 488B0050
ldr x0,[x1,x0,lsl #3] // 488B04C1
ldur x1,[x29,#-8] // 488B4DF8
ldrsw x12,12; ldr x0,[x0,x12]; b 8 // 488B80
ldrsw x12,12; ldr x0,[x28,x12]; b 8 // 488B8424
ldrsw x12,12; ldr x0,[x29,x12]; b 8 // 488B85
ldrsw x12,12; ldr x1,[x29,x12]; b 8 // 488B8D
ldrsw x12,12; ldr x2,[x29,x12]; b 8 // 488B95
ldrsw x12,12; ldr x28,[x29,x12]; b 8 // 488BA5
ldrsw x12,12; add x0,x0,x12; b 8 // 488D80
ldrsw x12,12; add x0,x29,x12; b 8 // 488D85
ldrsw x12,12; add x1,x29,x12; b 8 // 488D8D
sdiv x12,x0,x1; msub x2,x12,x1,x0; mov x0,x12 // 489948F7F9
ldr x0,8; b 12 // 48B8
lsr x0,x0,#1 // 48D1E8
lsr x0,x0,#32 // 48C1E820
negs x0,x0 // 48F7D8
sub x0,x29,x0,lsl #3; ldrsw x12,12; add x0,x0,x12; b 8 // 48F7D8488D84C5
ldrsw x12,20; ldr x13,[x29,x12]; adds x13,x13,#1; str x13,[x29,x12]; b 8 // 48FF85
adds x0,x0,#1 // 48FFC0
subs x0,x0,#1 // 48FFC8
ldr w12,12; cmp x10,x12; b 8 // 4983FA
ldr x8,8; b 12 // 49B8
cmp x0,x8 // 4C39C0
ldrsw x12,12; str x8,[x1,x12]; b 8 // 4C8981
ldrsw x12,12; str x11,[x29,x12]; b 8 // 4C899D
ldrsw x12,12; ldr x8,[x0,x12]; b 8 // 4C8B80
ldrsw x12,12; add x11,x29,x12; b 8 // 4C8D9D
cmp x10,#0 // 4D85D2
str x0,[x28,#-8]!; str x2,[x28,#-8]!; str x10,[x28,#-8]! // 50524152
str x0,[x28,#-8]!; ldr w12,12; str x12,[x28,#-8]!; b 8 // 506A
str x1,[x28,#-8]!; str x0,[x28,#-8]! // 5150
str x29,[x28,#-8]!; mov x29,x28; ldr w12,12; sub x28,x28,x12; b 8 // 554889E54881EC
ldr x1,[x28],#8; str x0,[x1] // 59488901
fcmp d0,d1 // 660F2EC1
fmov x0,d0 // 66480F7EC0
ldrsw x12,12; str x12,[x28,#-8]!; b 8 // 68
mov x12,#-1; str x12,[x28,#-8]! // 6AFF
mov x0,#1 // B801000000
mov x2,#1 // BA01000000
mov x28,x29; ldr x29,[x28],#8; ldr x14,[x28],#8; br x14 // C9C3
fadd d0,d0,d1 // F20F58C1
fmul d0,d0,d1 // F20F59C1
fsub d0,d0,d1 // F20F5CC1
fdiv d0,d0,d1 // F20F5EC1
scvtf d0,x0; ldr x1,8; b 12 // F2480F2AC048B9
scvtf d1,x1; fdiv d0,d0,d1; fmov x0,d0 // F2480F2AC9F20F5EC166480F7EC0
add x0,x0,#1 // FFC0
ldaxr x12,[x0]; adds x12,x12,#1; stlxr w13,x12,[x0]; cbnz w13,.-12 // F048FF00
ldaxr x12,[x0]; subs x12,x12,#1; stlxr w13,x12,[x0]; cbnz w13,.-12 // F048FF08
ldaxr x12,[x0]; cmp x12,#0; b.eq .+20; adds x12,x12,#1; stlxr w13,x12,[x0]; cbnz w13,.-20; b .+8; clrex; mov x0,x12 // 4889C1488B014885C0740E488D5001F0480FB11175F048FFC0
