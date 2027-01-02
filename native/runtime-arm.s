// Linux AArch64. x28 is an eight-byte slot stack separate from the system SP.
// x19..x27 hold runtime state. User code uses x0..x14, x28 and x29.
.text
.macro done
    ldr x14,[x28],#8
    br x14
.endm
runtime_begin:
    b startup
.org 8
    b print_char
.org 16
main_slot:
    nop
.org 24
    b append_item
.org 32
    b read_input
.org 40
    b free_list
.org 48
    b byte_at
.org 56
    b command
.org 64
    b slice
.org 72
    b stderr_on
.org 80
    b equal
.org 88
    b stderr_off
.org 96
    b load
.org 104
    b print_double
.org 112
    b store
.org 120
    b read_text
.org 128
    b flush
.org 136
    b create_text
.org 144
    b print_text
.org 152
    b append_text
.org 160
    b print_int
.org 168
    b overwrite_text
.org 176
    b print_bool
.org 184
    b start_task
.org 192
    b newline
.org 200
    b join_task
.org 208
    b fail
.org 216
    b channel_try
.org 224
    b trap
.org 232
    b next_char
.org 240
    b linked_start
.org 248
linked_bytes: .word 0
linked_start:
    stp x19,x20,[sp,#-96]!
    stp x21,x22,[sp,#16]
    stp x23,x24,[sp,#32]
    stp x25,x26,[sp,#48]
    stp x27,x28,[sp,#64]
    stp x29,x30,[sp,#80]
    sub x24,x1,#8
    // The driver links above 64 MiB. A hint never replaces another mapping.
    mov x0,#0x400000
    mov x1,#0x3500000
    mov x2,#3
    mov x3,#0x22
    mov x4,#-1
    mov x5,#0
    mov x8,#222
    svc #0
    mov x9,#0x400000
    cmp x0,x9
    b.ne linked_failed
    // Retain the unmapped stack guard below the standalone value stack.
    mov x0,#0x1900000
    mov x1,#0x500000
    mov x8,#215
    svc #0
    cbnz x0,linked_failed
    mov x9,#0x400000
    add x9,x9,#512
    adr x10,runtime_begin
    ldr w11,linked_bytes
linked_copy:
    ldrb w12,[x10],#1
    strb w12,[x9],#1
    subs w11,w11,#1
    b.ne linked_copy
    mov x19,#0
    mov x20,#1
    mov x22,#0
    mov x23,#0
    mov x25,#0x800000
    mov x26,#0
    mov x27,#0x610000
    mov x28,#0x2600000
    adr x14,linked_success
    str x14,[x28,#-8]!
    b main_slot
linked_failed:
    mov x0,#1
    b linked_done
linked_success:
    mov x0,#0
linked_done:
    ldp x29,x30,[sp,#80]
    ldp x27,x28,[sp,#64]
    ldp x25,x26,[sp,#48]
    ldp x23,x24,[sp,#32]
    ldp x21,x22,[sp,#16]
    ldp x19,x20,[sp],#96
    ret
startup:
    mov x26,#0
    mov x19,#0
    mov x20,#1
    mov x22,#0
    mov x23,#0
    mov x24,sp
    mov x25,#0x800000
    mov x27,#0x610000
    mov x28,#0x2600000
    adr x14,success
    str x14,[x28,#-8]!
    b main_slot
success:
    mov x0,#0
    b terminate
exit_error:
    mov x0,#1
terminate:
    mov x8,#94
    svc #0
    brk #0
command:
    mov x14,#0x600000
    ldr x13,[x14,#0x4b8]
    cbnz x13,walk_request
    mov x12,#0x1000000
    add x12,x12,#0x110
    mov x13,#2
    str x13,[x12],#8
    ldr x3,[x24]
    mov x0,#0
    cmp x3,#1
    b.eq command_done
    ldr x4,[x24,#16]
    cmp x3,#2
    b.ne command_file
    adr x5,version_word
    bl match_word
    mov x0,#3
    b command_done
command_file:
    ldrb w6,[x4]
    cmp w6,#103
    b.ne command_init
    cmp x3,#4
    b.hi usage
    adr x5,get_word
    bl match_word
    mov x4,#0x750000
    mov w5,#46
    strh w5,[x4]
    mov x26,#21
    str x26,[x14,#0x4b8]
    mov x0,#23
    b command_done
command_init:
    cmp w6,#105
    b.ne format_command
    cmp x3,#3
    b.ne usage
    adr x5,init_word
    bl match_word
    adr x22,manifest_name
    mov x26,#6 // Fresh non-executable output.
    ldr x4,[x24,#24]
    mov x5,#0x760000
    mov x6,#0
module_argument:
    ldrb w7,[x4,x6]
    cbz w7,module_ready
    cmp x6,#255
    b.hs usage
    strb w7,[x5,x6]
    add x6,x6,#1
    b module_argument
module_ready:
    orr x5,x5,x6,lsl #32
    str x5,[x14,#0x4b0]
    mov x0,#16
    b command_done
format_command:
    cmp w6,#100
    b.ne try_fmt
    ldrb w7,[x4,#1]
    cmp w7,#111
    b.ne check_command
    cmp x3,#4
    b.hi usage
    adr x5,doc_word
    bl match_word
    mov x26,#24
    b open_input
try_fmt:
    cmp w6,#102
    b.ne check_command
    adr x5,fmt_word
    bl match_word
    mov x26,#6
    cmp x3,#3
    b.eq open_input
    cmp x3,#5
    b.eq output_flag
    cmp x3,#4
    b.ne usage
    ldr x4,[x24,#32]
    ldrb w6,[x4]
    cmp w6,#45
    b.ne usage
    ldrb w6,[x4,#1]
    cmp w6,#119
    b.ne format_check
    adr x5,write_flag
    bl match_word
    mov x26,#8
    b open_input
format_check:
    adr x5,check_flag
    bl match_word
    mov x26,#7
    b open_input
check_command:
    mov x26,#2
    cmp x3,#3
    b.ne command_build
    ldrb w6,[x4]
    cmp w6,#100
    b.ne verify_command
    adr x5,digest_word
    bl match_word
    mov x26,#20
    b open_input
verify_command:
    cmp w6,#118
    b.ne run_command
    adr x5,verify_word
    bl match_word
    mov x26,#17
    b open_input
run_command:
    cmp w6,#114
    b.ne check_source
    adr x5,run_word
    bl match_word
    mov x26,#1
    mov x6,#0x600000
    str x26,[x6,#0x4e0]
    b open_input
check_source:
    adr x5,check_word
    bl match_word
    b open_input
command_build:
    cmp x3,#7
    b.lo default_target
    tbz x3,#0,usage
    ldr x4,[x24,#48]
    ldrb w6,[x4]
    cmp w6,#45
    b.ne usage
    ldrb w6,[x4,#1]
    cmp w6,#45
    b.ne usage
    ldrb w6,[x4,#2]
    cmp w6,#116
    b.eq link_target
    sub x3,x3,#5
    cmp x3,#24
    b.hi usage
    add x6,x24,#48
    str x6,[x14,#0x568]
    mov x6,#0x1000000
    str x3,[x6,#0x370]
    b target_done
link_target:
    sub x3,x3,#7
    cbz x3,explicit_target
    cmp x3,#24
    b.hi usage
    add x6,x24,#64
    str x6,[x14,#0x568]
    mov x6,#0x1000000
    str x3,[x6,#0x370]
explicit_target:
    ldr x4,[x24,#48]
    adr x5,target_word
    bl match_word
    ldr x4,[x24,#56]
    ldrb w6,[x4]
    cbz w6,usage
    mov x7,#0
copy_target:
    ldrb w6,[x4,x7]
    cbz w6,target_done
    cmp x7,#15
    b.hs usage
    str x6,[x12,x7,lsl #3]
    add x7,x7,#1
    b copy_target
target_done:
    ldr x4,[x24,#16]
    mov x3,#5
default_target:
    cmp x3,#5
    b.ne usage
    mov x26,#1
    adr x5,build_word
    ldrb w6,[x4]
    cmp w6,#116
    b.ne command_output
    mov x26,#5
    adr x5,test_word
command_output:
    bl match_word
output_flag:
    ldr x4,[x24,#32]
    adr x5,output_word
    bl match_word
    ldr x22,[x24,#40]
open_input:
    mov x0,#-100
    ldr x1,[x24,#24]
    // Only a lone "-" keeps the default descriptor 0.
    ldrb w6,[x1]
    cmp w6,#45
    b.ne open_source_file
    ldrb w6,[x1,#1]
    cbnz w6,open_source_file
    cmp x26,#8
    b.eq usage
    b input_ready
open_source_file:
    mov x2,#0
    cmp x26,#6
    b.ls source_ready
format_input:
    mov x2,#0x8800 // AArch64 O_NOFOLLOW | O_NONBLOCK
source_ready:
    orr x2,x2,#0x80000 // O_CLOEXEC
    mov x8,#56
    svc #0
    tbnz x0,#63,file_error
    mov x19,x0
    cmp x26,#6
    b.eq input_ready
format_stat:
    mov x1,#0x740000
    add x1,x1,#0x2000
    mov x8,#80 // fstat
    svc #0
    cbnz x0,file_error
    ldr w6,[x1,#16]
    and w7,w6,#0xf000
    cmp w7,#0x4000
    b.eq walk_root
    cmp x26,#6
    b.hi require_regular
    mov x3,#0x600000
    ldr x3,[x3,#0x4b8]
    cbz x3,input_ready
require_regular:
    cmp w7,#0x8000
    b.ne file_error
    cmp x26,#8
    b.ne input_ready
    mov w7,#0x92 // At least one write bit must be set.
    tst w6,w7
    b.eq file_error
    ldr w6,[x1,#20]
    cmp w6,#1
    b.ne file_error
input_ready:
    cmp x26,#24
    b.ne input_mode_ready
    mov x14,#0x600000
    str x26,[x14,#0x4b8]
input_mode_ready:
    mov x14,#0x600000
    ldr x6,[x14,#0x568]
    cbz x6,link_ready
    cmp x26,#1
    b.ne usage
    mov x6,#27
    str x6,[x14,#0x4b8]
    mov x6,#0x1000000
    str x26,[x6,#0x340]
link_ready:
    mov x0,x26
command_done:
    done
// Match the Linux x64 64-frame directory stack. getdents64 shares its layout.
walk_root:
    mov x14,#0x600000
    ldr x3,[x14,#0x568]
    cbz x3,walk_mode
    cmp x26,#1
    b.ne usage
    mov x3,#0x1000000
    str x26,[x3,#0x340]
walk_mode:
    ldr x3,[x14,#0x4b8]
    cbnz x3,file_error
    mov x0,x19
    mov x8,#57
    svc #0
    ldr x1,[x24,#24]
    mov x2,#0x750000
    mov x3,#0
walk_root_copy:
    cmp x3,#4095
    b.hi file_error
    ldrb w4,[x1,x3]
    strb w4,[x2,x3]
    add x3,x3,#1
    cbnz w4,walk_root_copy
    str x26,[x14,#0x4b8]
    cmp x26,#7
    b.hs walk_formatter
    add x0,x26,#10
    done
walk_formatter:
    add x0,x26,#2
    done
walk_request:
    mov x0,#0x1000000
    ldr x0,[x0,#0x200]
    ldr x3,[x14,#0x4b0]
    str x3,[x14,#0x4c8]
    str xzr,[x14,#0x4b0]
    cmp x0,#10
    b.hs get_request
    cmp x0,#5
    b.eq package_input
    mov x9,#0x750000
    ldr x10,[x14,#0x4c0]
    mov x11,#0x780000
    add x11,x11,x10
    cmp x0,#1
    b.eq walk_enter
    cbz x10,file_error
    sub x11,x11,#8192
    cmp x0,#2
    b.eq walk_next
    cmp x0,#3
    b.ne walk_close
    mov x23,#0
    mov x0,#-100
    mov x1,x9
    b format_input
// Restore a single contiguous input and zero the future image workspace.
package_input:
    ldr x3,[x14,#0x568]
    cbz x3,package_map
    mov x3,#27
    str x3,[x14,#0x4b8]
package_map:
    mov x1,#0x1000000
    ldr x2,[x1,#0x210]
    cmp x2,#512
    b.hi file_error
    str x2,[x14,#0x4d0]
    ldr x3,[x1,#0x218]
    cmp x3,#0x100000
    b.hs file_error
    add x1,x1,x2,lsl #4
    ldr x23,[x1,#0x400] // Last boundary excludes the path strings.
    cmp x23,x3
    b.hi file_error
    str xzr,[x14,#0x4c8]
    mov x0,#0
package_byte:
    cmp x0,x3
    b.hs command_done
    ldr x2,[x25,x0,lsl #3]
    strb w2,[x27,x0]
    str xzr,[x25,x0,lsl #3]
    add x0,x0,#1
    b package_byte
walk_close:
    mov x0,x19
    mov x8,#57
    svc #0
    cbnz x0,file_error
    done
walk_enter:
    cmp x10,#0x80000
    b.hs file_error
    mov x0,#-100
    mov x1,x9
    mov x2,#0xc000 // O_DIRECTORY | O_NOFOLLOW
    mov x8,#56
    svc #0
    tbnz x0,#63,file_error
    str x0,[x11]
    mov x3,#0
walk_prefix:
    ldrb w4,[x9,x3]
    cbz w4,walk_slash
    add x3,x3,#1
    b walk_prefix
walk_slash:
    mov w4,#47
    strb w4,[x9,x3]
    add x3,x3,#1
    str x3,[x11,#8]
    stp xzr,xzr,[x11,#16]
    add x10,x10,#8192
    str x10,[x14,#0x4c0]
    mov x0,#1
    done
walk_next:
    ldp x3,x4,[x11,#16]
    cmp x3,x4
    b.lo walk_entry
    ldr x0,[x11]
    add x1,x11,#32
    mov x2,#8160
    mov x8,#61
    svc #0
    cmn x0,#4
    b.eq walk_next
    tbnz x0,#63,file_error
    cbz x0,walk_leave
    str x0,[x11,#24]
    mov x3,#0
walk_entry:
    add x1,x11,#32
    add x1,x1,x3
    ldrh w4,[x1,#16]
    add x3,x3,x4
    str x3,[x11,#16]
    ldr x3,[x11,#8]
    add x1,x1,#19
walk_name:
    cmp x3,#4095
    b.hi file_error
    ldrb w4,[x1],#1
    strb w4,[x9,x3]
    add x3,x3,#1
    cbnz w4,walk_name
    sub x3,x3,#1
    orr x4,x9,x3,lsl #32
    str x4,[x14,#0x4b0]
    mov x0,#-100
    mov x1,x9
    mov x2,#0x740000
    add x2,x2,#0x2000
    mov x3,#256 // AT_SYMLINK_NOFOLLOW
    mov x8,#79
    svc #0
    cbnz x0,file_error
    mov x4,#0x1000000
    ldr x5,[x2,#48]
    str x5,[x4,#0x318]
    ldr w4,[x2,#16]
    and w4,w4,#0xf000
    mov x0,#1
    cmp w4,#0x4000
    b.eq command_done
    mov x0,#2
    cmp w4,#0x8000
    b.eq command_done
    mov x4,#0x1000000
    ldr x4,[x4,#0x2a8]
    cbnz x4,file_error
    ldr x4,[x14,#0x4b8]
    cmp x4,#20
    b.eq file_error
    b walk_next
walk_leave:
    ldr x3,[x11,#8]
    sub x3,x3,#1
    strb wzr,[x9,x3]
    sub x10,x10,#8192
    str x10,[x14,#0x4c0]
    ldr x0,[x11]
    mov x8,#57
    svc #0
    cbnz x0,file_error
    done
match_word:
    ldrb w6,[x4],#1
    ldrb w7,[x5],#1
    cmp w6,w7
    b.ne usage
    cbnz w6,match_word
    ret
usage:
    mov x0,#4
    done
read_input:
    mov x1,#0x600000
    ldr x0,[x1,#0x4b0]
    cbnz x0,command_done
    cbnz x23,read_done
read_loop:
    mov x0,x19
    add x1,x27,x23
    mov x2,#0x100000
    subs x2,x2,x23
    b.eq trap
    mov x8,#63
    svc #0
    cmn x0,#4
    b.eq read_loop
    tbnz x0,#63,file_error
    add x23,x23,x0
    cbnz x0,read_loop
read_done:
    orr x0,x27,x23,lsl #32
    done
load:
    ldr x1,[x28,#8]
    lsr x2,x1,#21
    cbnz x2,trap
    ldr x0,[x25,x1,lsl #3]
    done
store:
    ldr x1,[x28,#16]
    lsr x2,x1,#21
    cbnz x2,trap
    ldr x0,[x28,#8]
    str x0,[x25,x1,lsl #3]
    done
flush:
    cbz x22,pack
    mov x0,#-100
    mov x1,x22
    mov x2,#193
    mov x3,#493
    cmp x26,#6
    b.ne destination_mode
    mov x3,#384 // Formatted source is private and non-executable.
destination_mode:
    mov x8,#56
    svc #0
    tbnz x0,#63,file_error
    mov x20,x0
pack:
    ldr x2,[x28,#8]
    mov x1,#0x1800000
    cmp x2,#0x100000
    b.hi trap
    mov x3,x2
pack_loop:
    cbz x3,packed
    sub x3,x3,#1
    ldr x4,[x25,x3,lsl #3]
    strb w4,[x1,x3]
    b pack_loop
packed:
    mov x3,#0x600000
    ldr x3,[x3,#0x4e0]
    cbnz x3,run_program
    cmp x26,#8
    b.ne write
    // Create a sibling exclusively and rename only after a successful close.
    mov x9,x2
    ldr x10,[x24,#24]
    mov x11,#0x600000
    ldr x11,[x11,#0x4b8]
    cbz x11,format_single
    mov x10,#0x750000
format_single:
    mov x11,#0x740000
    mov x3,#0
copy_format_path:
    cmp x3,#4091
    b.hi file_error
    ldrb w4,[x10,x3]
    cbz w4,format_suffix
    strb w4,[x11,x3]
    add x3,x3,#1
    b copy_format_path
format_suffix:
    mov w4,#0x742e
    movk w4,#0x706d,lsl #16
    str x4,[x11,x3]
    mov x0,#-100
    mov x1,x11
    mov x2,#193
    mov x3,#384
    mov x8,#56
    svc #0
    tbnz x0,#63,file_error
    mov x12,x0
    mov x1,#0x1800000
    mov x2,x9
format_write:
    cbz x2,format_mode
    mov x0,x12
    mov x8,#64
    svc #0
    cmn x0,#4
    b.eq format_write
    cmp x0,#0
    b.le format_abort
    add x1,x1,x0
    sub x2,x2,x0
    b format_write
format_mode:
    mov x0,x12
    ldr w1,[x11,#0x2010]
    and w1,w1,#511
    mov x8,#52 // fchmod
    svc #0
    cbnz x0,format_abort
    mov x0,x12
    mov x8,#82 // fsync
    svc #0
    cbnz x0,format_abort
    mov x0,x12
    mov x8,#57
    svc #0
    cbnz x0,format_remove
    mov x0,#-100
    mov x1,x11
    mov x2,#-100
    mov x3,x10
    mov x8,#38 // renameat
    svc #0
    cbnz x0,format_remove
    done
format_abort:
    mov x0,x12
    mov x8,#57
    svc #0
format_remove:
    mov x0,#-100
    mov x1,x11
    mov x2,#0
    mov x8,#35
    svc #0
    b file_error
// Create a private temporary executable, wait for the child, and remove it.
run_program:
    mov x19,x2
    mov x21,#0x740000
    mov x0,x21
    adr x1,run_prefix
    mov x2,#17
run_prefix_copy:
    ldrb w3,[x1],#1
    strb w3,[x0],#1
    subs x2,x2,#1
    b.ne run_prefix_copy
    mov x1,#8
    mov x2,#0
    mov x8,#278 // getrandom
    svc #0
    cmp x0,#8
    b.ne run_failed
    add x1,x21,#17
    ldr x2,[x1]
    mov x3,#16
run_digits:
    and w4,w2,#15
    add w4,w4,#97
    strb w4,[x1],#1
    lsr x2,x2,#4
    subs x3,x3,#1
    b.ne run_digits
    strb wzr,[x1]
    mov x0,#-100
    mov x1,x21
    mov x2,#193 // O_WRONLY | O_CREAT | O_EXCL
    mov x3,#448 // 0700
    mov x8,#56
    svc #0
    tbnz x0,#63,run_failed
    mov x22,x0
    mov x1,#0x1800000
    mov x2,x19
run_write:
    mov x0,x22
    mov x8,#64
    svc #0
    cmn x0,#4
    b.eq run_write
    cmp x0,#0
    b.le run_close_error
    add x1,x1,x0
    subs x2,x2,x0
    b.ne run_write
    mov x0,x22
    mov x8,#57
    svc #0
    cbnz x0,run_remove_error
    mov x0,#17 // clone with SIGCHLD and separate address space
    mov x1,#0
    mov x2,#0
    mov x3,#0
    mov x4,#0
    mov x8,#220
    svc #0
    tbnz x0,#63,run_remove_error
    cbz x0,run_child
    mov x22,x0
    sub sp,sp,#16
run_wait:
    mov x0,x22
    mov x1,sp
    mov x2,#0
    mov x3,#0
    mov x8,#260 // wait4
    svc #0
    cmn x0,#4
    b.eq run_wait
    tbnz x0,#63,run_remove_error
    bl run_unlink
    cbnz x0,run_failed
    ldrb w0,[sp]
    and w0,w0,#127
    cbz w0,run_status
    add w0,w0,#128
    b terminate
run_status:
    ldrb w0,[sp,#1]
    b terminate
run_child:
    stp x21,xzr,[sp,#-16]!
    mov x0,x21
    mov x1,sp
    ldr x2,[x24]
    add x2,x24,x2,lsl #3
    add x2,x2,#16 // envp
    mov x8,#221 // execve
    svc #0
    b run_failed
run_unlink:
    mov x0,#-100
    mov x1,x21
    mov x2,#0
    mov x8,#35
    svc #0
    ret
run_close_error:
    mov x0,x22
    mov x8,#57
    svc #0
run_remove_error:
    bl run_unlink
run_failed:
    adr x1,run_error
    mov x2,#19
    b report
run_prefix: .ascii "/tmp/parmanu-run-"
    .balign 4
byte_at:
    ldr x1,[x28,#16]
    ldr x2,[x28,#8]
    cmp x2,x1,lsr #32
    b.hs absent
    mov w1,w1
    ldrb w0,[x1,x2]
    done
absent:
    mov x0,#-1
    done
slice:
    ldr x1,[x28,#24]
    ldr x2,[x28,#16]
    ldr x3,[x28,#8]
    lsr x4,x1,#32
    mov w1,w1
    cmp x3,x4
    b.hi trap
    cmp x2,x3
    b.hi trap
    b.eq slice_end
    ldrb w5,[x1,x2]
    and w5,w5,#192
    cmp w5,#128
    b.eq trap
slice_end:
    cmp x3,x4
    b.eq slice_ok
    ldrb w5,[x1,x3]
    and w5,w5,#192
    cmp w5,#128
    b.eq trap
slice_ok:
    sub x3,x3,x2
    add x0,x1,x2
    orr x0,x0,x3,lsl #32
    done
equal:
    ldr x1,[x28,#16]
    ldr x2,[x28,#8]
    lsr x3,x1,#32
    mov x0,#0
    cmp x3,x2,lsr #32
    b.ne unequal
    mov w1,w1
    mov w2,w2
compare_loop:
    cbz x3,same
    sub x3,x3,#1
    ldrb w4,[x1,x3]
    ldrb w5,[x2,x3]
    cmp w4,w5
    b.eq compare_loop
unequal:
    done
same:
    mov x0,#1
    done
stderr_on:
    mov x21,x20
    mov x20,#2
    done
stderr_off:
    mov x20,x21
    done
print_text:
    ldr x1,[x28,#8]
    lsr x2,x1,#32
    mov w1,w1
    b write
newline:
    adr x1,lf
    mov x2,#1
    b write
print_bool:
    ldr x0,[x28,#8]
    adr x1,yes
    mov x2,#4
    cbnz x0,write
    adr x1,no
    mov x2,#5
    b write
print_int:
    ldr x3,[x28,#8]
    bl decimal
write:
    bl write_all
    done
write_all:
    cbz x2,written
    mov x0,x20
    mov x8,#64
    svc #0
    cmn x0,#4
    b.eq write_all
    cmp x0,#0
    b.le exit_error
    add x1,x1,x0
    sub x2,x2,x0
    b write_all
written:
    ret
decimal:
    mov x1,x27
    mov x4,#10
    cmp x3,#0
    cneg x5,x3,lt
digits:
    udiv x6,x5,x4
    msub x7,x6,x4,x5
    add w7,w7,#48
    strb w7,[x1,#-1]!
    mov x5,x6
    cbnz x5,digits
    tbz x3,#63,number_end
    mov w7,#45
    strb w7,[x1,#-1]!
number_end:
    sub x2,x27,x1
    ret
fail:
    mov x20,#2
    // Find the source file containing the absolute cursor.
    mov x14,#0x600000
    ldr x3,[x14,#0x4d0]
    cbz x3,fail_path
    mov x4,#0x1000000
    add x4,x4,#0x400
    ldr x5,[x28,#16]
find_unit:
    sub x3,x3,#1
    add x6,x4,x3,lsl #4
    ldp x7,x8,[x6]
    cmp x7,x5
    b.ls found_unit
    cbnz x3,find_unit
    b fail_path
found_unit:
    str x7,[x14,#0x4d8]
    mov w6,w8
    cmp x6,x27
    b.lo fail_path
    add x6,x6,x8,lsr #32
    sub x6,x6,x27
    cmp x6,#0x100000
    b.hi fail_path
    str x8,[x14,#0x4c8]
fail_path:
    bl walk_diagnostic
    adr x1,prefix
    mov x2,#14
    bl write_all
    ldr x3,[x28,#16]
    mov x4,#0x600000
    ldr x4,[x4,#0x4d8]
    sub x3,x3,x4
    bl decimal
    bl write_all
    adr x1,colon
    mov x2,#2
    bl write_all
    ldr x1,[x28,#8]
    lsr x2,x1,#32
    mov w1,w1
    bl write_all
    ldr x9,[x28,#16]
    cmp x9,x23
    b.hi end_diagnostic
    mov x10,#1
    mov x11,#1
    mov x12,#0x600000
    ldr x12,[x12,#0x4d8]
position_loop:
    cmp x12,x9
    b.hs position_ready
    ldrb w13,[x27,x12]
    add x12,x12,#1
    cmp w13,#10
    b.ne column
    add x10,x10,#1
    mov x11,#1
    b position_loop
column:
    and w13,w13,#192
    cmp w13,#128
    cinc x11,x11,ne
    b position_loop
position_ready:
    adr x1,line_label
    mov x2,#7
    bl write_all
    mov x3,x10
    bl decimal
    bl write_all
    adr x1,column_label
    mov x2,#9
    bl write_all
    mov x3,x11
    bl decimal
    bl write_all
    adr x1,close_label
    mov x2,#1
    bl write_all
end_diagnostic:
    adr x1,lf
    mov x2,#1
    b report
walk_diagnostic:
    mov x1,#0x600000
    ldr x1,[x1,#0x4c8]
    cbz x1,walk_silent
    mov x15,x30
    lsr x2,x1,#32
    mov w1,w1
    bl write_all
    adr x1,colon
    mov x2,#2
    bl write_all
    mov x30,x15
walk_silent:
    ret
file_error:
    mov x20,#2
    bl walk_diagnostic
    adr x1,open_error
    mov x2,#17
    b report
trap:
    adr x1,panic_msg
    mov x2,#14
report:
    mov x20,#2
    bl write_all
    b exit_error
yes: .ascii "true"
no: .ascii "false"
lf: .byte 10
prefix: .ascii "error at byte "
colon: .ascii ": "
line_label: .ascii " (line "
column_label: .ascii ", column "
close_label: .ascii ")"
panic_msg: .ascii "runtime error\n"
open_error: .ascii "cannot open file\n"
verify_word: .asciz "verify-lock"
digest_word: .asciz "digest"
get_word: .asciz "get"
doc_word: .asciz "doc"
.include "get-arm.s"

.align 2
// Parent frame record matches the x64 layout. The caller skips the
// inline worker jump. The child starts with a private slot stack.
start_task:
    ldr x9,[x28,#8]
    ldr x12,[x28]
    str x12,[x9,#8]
    add x12,x12,#4
    str x12,[x28]
    mov x0,#0
    mov x1,#0x800000
    mov x2,#3
    mov x3,#0x22
    mov x4,#-1
    mov x5,#0
    mov x8,#222
    svc #0
    tbnz x0,#63,task_error
    str x0,[x9]
    add x1,x0,#0x800,lsl #12
    add x2,x9,#24
    mov x3,#0
    mov x4,x2
    mov x0,#0xf00
    movk x0,#0x35,lsl #16
    mov x8,#220
    svc #0
    tbnz x0,#63,task_error
    cbz x0,task_child
    done
task_child:
    sub x28,sp,#0x100,lsl #12
    ldr x12,[x9,#16]
    str x12,[x28,#-8]!
    adr x12,task_exit
    str x12,[x28,#-8]!
    ldr x12,[x9,#8]
    br x12
task_exit:
    mov x0,#0
    mov x8,#93
    svc #0
    brk #0
task_error:
    b trap
join_task:
    ldr x9,[x28,#8]
    add x11,x9,#24
task_wait:
    ldar w2,[x11]
    cbz w2,task_reclaim
    mov x0,x11
    mov x1,#0
    mov x3,#0
    mov x8,#98
    svc #0
    cbz x0,task_wait
    cmn x0,#11
    b.eq task_wait
    cmn x0,#4
    b.eq task_wait
    b trap
task_reclaim:
    ldr x0,[x9]
    mov x1,#0x800000
    mov x8,#215
    svc #0
    cbnz x0,task_error
    done
version_word: .asciz "version"
build_word: .asciz "build"
check_word: .asciz "check"
run_word: .asciz "run"
run_error: .ascii "cannot run program\n"
manifest_name: .asciz "parmanu.mod"
init_word: .asciz "init"
fmt_word: .asciz "fmt"
check_flag: .asciz "--check"
write_flag: .asciz "-w"
test_word: .asciz "test"
output_word: .asciz "-o"
target_word: .asciz "--target"
.balign 4
// The allocation length precedes the first element, as on Linux x64.
append_item:
    ldr x9,[x28,#16]
    ldp x6,x7,[x9]
    cmp x6,x7
    b.lo append_ready
    cbnz x6,append_grow
    mov x7,#4
    mov x0,#0
    mov x1,#40
    mov x2,#3
    mov x3,#34
    mov x4,#-1
    mov x5,#0
    mov x8,#222
    svc #0
    b append_allocated
append_grow:
    mov x0,#0x10000000
    cmp x6,x0
    b.hs trap
    lsl x7,x6,#1
    ldr x0,[x9,#16]
    sub x0,x0,#8
    ldr x1,[x0]
    lsl x2,x7,#3
    add x2,x2,#8
    mov x3,#1
    mov x8,#216
    svc #0
append_allocated:
    tbnz x0,#63,trap
    lsl x1,x7,#3
    add x1,x1,#8
    str x1,[x0],#8
    stp x7,x0,[x9,#8]
append_ready:
    ldr x0,[x9,#16]
    ldr x1,[x28,#8]
    str x1,[x0,x6,lsl #3]
    add x6,x6,#1
    str x6,[x9]
    done
free_list:
    ldr x0,[x28,#8]
    cbz x0,empty_list
    sub x0,x0,#8
    ldr x1,[x0]
    mov x8,#215
    svc #0
    cbnz x0,trap
empty_list:
    done

// Scale the magnitude, round to nearest even and trim implicit precision.
print_double:
    ldp x9,x3,[x28,#8]
    fmov d0,x3
    fabs d0,d0
    mov x5,#6
    cmp x9,#0
    csel x5,x5,x9,lt
    mov x6,x5
    mov x4,#10
    mov x7,#1
scale:
    cbz x6,scaled
    mul x7,x7,x4
    sub x6,x6,#1
    b scale
scaled:
    scvtf d1,x7
    fmul d0,d0,d1
    fcvtzu x6,d0
    tbnz x6,#63,trap
    fcmp d0,d0
    b.vs trap
    fcvtns x6,d0
    mov x1,x27
fraction:
    cbz x5,whole
    udiv x7,x6,x4
    msub x8,x7,x4,x6
    mov x6,x7
    sub x5,x5,#1
    tbz x9,#63,write_fraction
    cmp x1,x27
    b.ne write_fraction
    cbz x8,fraction
write_fraction:
    add w8,w8,#48
    strb w8,[x1,#-1]!
    b fraction
whole:
    mov x5,x6
    cmp x1,x27
    b.eq double_digits
    mov w8,#46
    strb w8,[x1,#-1]!
double_digits:
    bl digits
    b write

next_char:
    ldp x2,x1,[x28,#8]
    lsr x3,x1,#32
    mov w1,w1
    cmp x2,x3
    b.hs absent
    bl decode_scalar
    tbnz w0,#31,trap
    done
invalid_scalar:
    mov w0,#-1
    ret
decode_scalar:
    ldrb w0,[x1,x2]
    add x2,x2,#1
    cmp w0,#128
    b.lo decoded
    cmp w0,#194
    b.lo invalid_scalar
    mov x4,#1
    mov w5,#31
    mov w6,#128
    cmp w0,#224
    b.lo decode_start
    mov x4,#2
    mov w5,#15
    mov w6,#2048
    cmp w0,#240
    b.lo decode_start
    cmp w0,#244
    b.hi invalid_scalar
    mov x4,#3
    mov w5,#7
    mov w6,#65536
decode_start:
    and w0,w0,w5
decode_loop:
    cmp x2,x3
    b.hs invalid_scalar
    ldrb w7,[x1,x2]
    sub w7,w7,#128
    cmp w7,#63
    b.hi invalid_scalar
    orr w0,w7,w0,lsl #6
    add x2,x2,#1
    subs x4,x4,#1
    b.ne decode_loop
    cmp w0,w6
    b.lo invalid_scalar
    mov w5,#0x110000
    cmp w0,w5
    b.hs invalid_scalar
    lsr w5,w0,#11
    cmp w5,#27
    b.eq invalid_scalar
decoded:
    ret
// Match the x64 process-lifetime arena and probe one byte past each limit.
overwrite_text:
    mov x17,#3
    b text_write_path
append_text:
    mov x17,#2
    b text_write_path
create_text:
    mov x17,#1
text_write_path:
    ldr x1,[x28,#16]
    b text_open
read_text:
    mov x17,#0
    ldr x1,[x28,#8]
text_open:
    lsr x2,x1,#32
    mov w1,w1
    cbz x2,text_failed
    cmp x2,#4095
    b.hi text_failed
    mov x3,#0x740000
    mov x4,#0
text_path:
    ldrb w5,[x1,x4]
    cbz w5,text_failed
    strb w5,[x3,x4]
    add x4,x4,#1
    cmp x4,x2
    b.lo text_path
    strb wzr,[x3,x4]
    mov x0,#-100
    mov x1,x3
    mov x2,#0
    cbz x17,text_openat
    mov x2,#1025 // O_WRONLY | O_APPEND
    cmp x17,#2
    b.eq text_openat
    mov x2,#513 // O_WRONLY | O_TRUNC
    cmp x17,#3
    b.eq text_openat
    mov x2,#193 // O_WRONLY | O_CREAT | O_EXCL
    mov x3,#384 // 0600
text_openat:
    mov x8,#56
    svc #0
    tbnz x0,#63,text_failed
    mov x9,x0
    mov x11,#0
    cbz x17,text_begin_read
    ldr x12,[x28,#8]
    lsr x13,x12,#32
    mov w12,w12
text_write:
    cmp x11,x13
    b.eq text_close
    mov x0,x9
    add x1,x12,x11
    sub x2,x13,x11
    mov x8,#64
    svc #0
    cmn x0,#4
    b.eq text_write
    cmp x0,#0
    b.le text_io_error
    add x11,x11,x0
    b text_write
text_begin_read:
    mov x15,#0x600000
    ldr x16,[x15,#0x4a0]
    mov x12,#0x2800000
    add x12,x12,x16
    mov x13,#0x1000000
    sub x13,x13,x16
    mov x14,#0x100000
    cmp x13,x14
    csel x13,x13,x14,lo
text_read:
    mov x0,x9
    add x1,x12,x11
    sub x2,x13,x11
    add x2,x2,#1
    mov x8,#63
    svc #0
    cmn x0,#4
    b.eq text_read
    tbnz x0,#63,text_io_error
    cbz x0,text_close
    add x11,x11,x0
    cmp x11,x13
    b.ls text_read
text_io_error:
    mov x11,#-1
text_close:
    mov x0,x9
    mov x8,#57
    svc #0
    cbnz x0,text_failed
    tbnz x11,#63,text_failed
    cbz x17,text_begin_validate
    mov x0,x11
    mov x10,#0
    done
text_begin_validate:
    mov x1,x12
    mov x2,#0
    mov x3,x11
text_validate:
    cmp x2,x3
    b.eq text_ok
    bl decode_scalar
    tbnz w0,#31,text_failed
    b text_validate
text_ok:
    add x16,x16,x11
    str x16,[x15,#0x4a0]
    orr x0,x12,x11,lsl #32
    mov x10,#0
    done
text_failed:
    mov x0,#0
    mov x10,#100
    done
print_char:
    ldr x3,[x28,#8]
    mov x1,x27
    cmp x3,#128
    b.lo first_byte
    mov w4,#1
    mov w5,#192
    cmp x3,#2048
    b.lo continuation
    mov w4,#2
    mov w5,#224
    cmp x3,#65536
    b.lo continuation
    mov w4,#3
    mov w5,#240
continuation:
    and w6,w3,#63
    orr w6,w6,#128
    strb w6,[x1,#-1]!
    lsr x3,x3,#6
    subs w4,w4,#1
    b.ne continuation
    orr w3,w3,w5
first_byte:
    strb w3,[x1,#-1]!
    sub x2,x27,x1
    b write

.align 2
// Same four-word header and operation codes as the x64 runtime.
channel_try:
    mov w15,#0
    ldr x9,[x28,#24]
channel_reserve:
    ldaxr w12,[x9]
    cbnz w12,channel_busy
    mov w12,#1
    stxr w13,w12,[x9]
    cbnz w13,channel_reserve
    ldr w12,[x9,#4]
    sub w12,w12,w15
    str w12,[x9,#4]
    ldr w11,[x9,#8]
    ldr x12,[x9,#16]
    ldr x13,[x9,#24]
    add x14,x9,#32
    ldr x0,[x28,#8]
    cmp x0,#4
    b.eq channel_close
    cmp x0,#5
    b.eq channel_cancel
    cmp x0,#6
    b.eq channel_cancelled
    tbnz x0,#0,channel_receive
    cmp x11,x13
    b.hs channel_unavailable
    add x12,x12,x11
    subs x0,x12,x13
    csel x12,x0,x12,hs
    ldr x0,[x28,#16]
    str x0,[x14,x12,lsl #3]
    add w11,w11,#1
    mov x0,#1
    b channel_changed
channel_receive:
    tst w11,#0x3fffffff
    b.eq channel_unavailable
    ldr x0,[x14,x12,lsl #3]
    add x12,x12,#1
    cmp x12,x13
    csel x12,xzr,x12,eq
    sub w11,w11,#1
    str x12,[x9,#16]
    mov x2,#1
    b channel_changed
channel_cancelled:
    ubfx w0,w11,#30,#1
    stlr wzr,[x9]
    done
channel_cancel:
    mov w11,#0xc0000000
    b channel_changed
channel_close:
    orr w11,w11,#0x80000000
channel_changed:
    str w11,[x9,#8]
    ldr w12,[x9,#4]
    stlr wzr,[x9]
    cbz w12,channel_done
    mov x12,x0
    mov x13,x2
    add x0,x9,#8
    mov x1,#1
    mov w2,#0x7fffffff
    mov x8,#98
    svc #0
    tbnz x0,#63,channel_error
    mov x0,x12
    mov x2,x13
channel_done:
    done
channel_busy:
    clrex
    ldr x0,[x28,#8]
    cmp x0,#2
    b.lo channel_miss
    yield
    b channel_reserve
channel_unavailable:
    tbnz w11,#31,channel_release
    cmp x0,#2
    b.lo channel_release
    ldr w12,[x9,#4]
    add w12,w12,#1
    str w12,[x9,#4]
    stlr wzr,[x9]
    add x0,x9,#8
    mov x1,#0
    mov w2,w11
    mov x3,#0
    mov x8,#98
    svc #0
    cbz x0,channel_retry
    cmn x0,#11
    b.eq channel_retry
    cmn x0,#4
    b.ne channel_error
channel_retry:
    mov w15,#1
    b channel_reserve
channel_error:
    b trap
channel_release:
    stlr wzr,[x9]
channel_miss:
    mov x0,#0
    mov x2,#0
    done
