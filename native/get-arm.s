// Directory command operations for the native dependency installer.
.balign 4
get_request:
    ldr x3,[x14,#0x4b8]
    cmp x3,#24
    b.ne installer_request
    cmp x0,#13
    b.eq get_allowed
    cmp x0,#11
    b.ls get_allowed
    b file_error
installer_request:
    cmp x3,#27
    b.eq get_allowed
    cmp x3,#21
    b.ne file_error
get_allowed:
    mov x12,x0
    cmp x12,#11
    b.ls get_argument
    mov x9,#0x730000
    ldr x10,=(0x800000 + 1070000 * 8)
    mov x4,#0
get_pack:
    cmp x4,#8192
    b.hs file_error
    ldr x5,[x10,x4,lsl #3]
    strb w5,[x9,x4]
    add x4,x4,#1
    cbnz w5,get_pack
    cmp x12,#19
    b.eq get_view
    cmp x12,#20
    b.eq get_root
    cmp x12,#16
    b.eq get_git
    mov x0,#-100
    mov x1,x9
    cmp x12,#12
    b.eq get_mkdir
    cmp x12,#13
    b.eq get_write
    cmp x12,#15
    b.ls get_move
    cmp x12,#18
    mov x2,#512
    csel x2,x2,xzr,eq
    mov x8,#35
    b get_syscall
get_mkdir:
    mov x2,#448
    mov x8,#34
    b get_syscall
get_move:
    mov x2,#-100
    mov x3,x9
get_second:
    ldrb w4,[x3],#1
    cbz w4,file_error
    cmp w4,#9
    b.ne get_second
    strb wzr,[x3,#-1]
    mov x8,#38
    cmp x12,#15
    b.eq get_syscall
    mov x8,#276 // renameat2, RENAME_NOREPLACE
    mov x4,#1
    ldr x5,[x14,#0x4b8]
    cmp x5,#27
    b.ne get_syscall
    mov x4,#0
    mov x8,#37 // linkat, matching the x64 publication path
get_syscall:
    svc #0
    cmp x0,#0
    cset x0,eq
    done
get_argument:
    mov x7,#0x710000
    cmp x3,#27
    b.ne regular_arg
    ldr x9,[x24,#40]
    cmp x12,#10
    b.eq get_copy
    add x7,x7,#4,lsl #12
    mov x5,#0x1000000
    ldr x6,[x5,#0x368]
    ldr x5,[x5,#0x370]
    cmp x6,x5
    b.hs file_error
    ldr x9,[x14,#0x568]
    ldr x9,[x9,x6,lsl #3]
    b get_copy
regular_arg:
    ldr x9,[x24,#24]
    cmp x12,#10
    b.eq get_copy
    add x7,x7,#4,lsl #12
    ldr x9,[x24,#32]
    cbnz x9,get_copy
    str x7,[x14,#0x4b0]
    b get_success
get_root:
    mov x7,#0x750000
    b get_copy
get_view:
    mov x7,#0x710000
    add x7,x7,#8,lsl #12
get_copy:
    mov x4,#0
get_next:
    cmp x4,#4095
    b.hs file_error
    ldrb w5,[x9,x4]
    strb w5,[x7,x4]
    add x4,x4,#1
    cbnz w5,get_next
    cmp x12,#20
    b.eq get_success
    sub x4,x4,#1
    orr x7,x7,x4,lsl #32
    str x7,[x14,#0x4b0]
    b get_success
get_write:
    mov x2,#193
    mov x3,#384
    mov x8,#56
    svc #0
    tbnz x0,#63,get_failure
    mov x3,#0x1000000
    ldr x2,[x3,#0x300]
    mov x4,#0
    mov x1,#0x1800000
    ldr x5,=(0x800000 + 1200000 * 8)
    ldr x6,=897152
    cmp x2,x6
    b.hi file_error
get_bytes:
    cmp x4,x2
    b.hs get_write_loop
    ldr x6,[x5,x4,lsl #3]
    strb w6,[x1,x4]
    add x4,x4,#1
    b get_bytes
get_write_loop:
    cbz x2,get_close
    mov x4,x0
    mov x8,#64
    svc #0
    mov x5,x0
    mov x0,x4
    cmn x5,#4
    b.eq get_write_loop
    cmp x5,#0
    b.le get_close
    sub x2,x2,x5
    add x1,x1,x5
    b get_write_loop
get_close:
    mov x8,#57
    svc #0
    orr x0,x0,x2
    cmp x0,#0
    cset x0,eq
    done
get_git:
    sub sp,sp,#288
    adr x4,get_git_path
    stp x4,x9,[sp]
    mov x3,#2
get_split:
    ldrb w4,[x9],#1
    cbz w4,get_spawn
    cmp w4,#9
    b.ne get_split
    strb wzr,[x9,#-1]
    cmp x3,#32
    b.hs file_error
    str x9,[sp,x3,lsl #3]
    add x3,x3,#1
    b get_split
get_spawn:
    str xzr,[sp,x3,lsl #3]
    mov x0,#17
    mov x1,#0
    mov x2,#0
    mov x3,#0
    mov x4,#0
    mov x8,#220
    svc #0
    tbnz x0,#63,get_wait_failed
    cbz x0,get_child
    mov x4,x0
get_wait:
    mov x0,x4
    mov x1,sp
    mov x2,#0
    mov x3,#0
    mov x8,#260
    svc #0
    cmn x0,#4
    b.eq get_wait
    tbnz x0,#63,get_wait_failed
    ldr w4,[sp]
    cbnz w4,get_wait_failed
    add sp,sp,#288
get_success:
    mov x0,#1
    done
get_wait_failed:
    add sp,sp,#288
get_failure:
    mov x0,#0
    done
get_child:
    adr x0,get_git_path
    mov x1,sp
    ldr x2,[x24]
    add x2,x24,x2,lsl #3
    add x2,x2,#16
    mov x8,#221
    svc #0
    mov x0,#127
    b terminate
get_git_path: .asciz "/usr/bin/env"
.ltorg
.balign 4
