# Windows x64. Internal calls push arguments left to right, result in rax.
# R15 is the delta from the preferred image base. Slot 16 jumps to main.
# Standard handles are cached after the import table. Keep API calls aligned.
.text
entry:
    jmp startup
.org 8
    jmp print_char
.org 16
main_slot:
    .space 5
.org 24
    jmp append_item
.org 32
    jmp read_input
.org 40
    jmp free_list
.org 48
    jmp byte_at
.org 56
    jmp command
.org 64
    jmp slice
.org 72
    jmp stderr_on
.org 80
    jmp equal
.org 88
    jmp stderr_off
.org 96
    jmp load
.org 104
    jmp print_double
.org 112
    jmp store
.org 120
    jmp read_text
.org 128
    jmp flush
.org 136
    jmp create_text
.org 144
    jmp print_text
.org 152
    jmp append_text
.org 160
    jmp print_int
.org 168
    jmp overwrite_text
.org 176
    jmp print_bool
.org 184
    jmp start_task
.org 192
    jmp newline
.org 200
    jmp join_task
.org 208
    jmp fail
.org 216
    jmp channel_try
.org 224
    jmp trap
.org 232
    jmp next_char
.org 240
# The C linker resolves main to this entry. Only the linked object writer
# fills the byte count and the Windows jump table. Normal entry skips both.
    jmp linked_start
.org 248
linked_bytes: .long 0
.org 256
.ifndef LINUX
linked_apis:
    .space 38*5
.endif
linked_start:
    push rbp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    push r15
    sub rsp, 40
.ifdef LINUX
    lea r12, [rsi-8]
    xor edi, edi
    mov esi, 0x3900000
    mov edx, 3
    mov r10d, 0x22
    mov r8, -1
    xor r9d, r9d
    mov eax, 9
    syscall
    test rax, rax
    js linked_failed
.else
    xor ecx, ecx
    mov edx, 0x3900000
    mov r8d, 0x3000
    mov r9d, 4
    call linked_apis+35*5
    test rax, rax
    jz linked_failed
.endif
    mov r15, rax
    # String handles contain offsets into the standalone image. Mirror its
    # bytes in non-executable storage. All calls stay in the linked text.
    lea rdi, [r15+0x401000]
    lea rsi, [rip+entry]
    mov ecx, [rip+linked_bytes]
    rep movsb
.ifdef LINUX
    mov [r15+0x600500], r12
    mov qword ptr [r15+0x600408], 1
    mov qword ptr [r15+0x600410], 2
.else
    lea rax, [rip+linked_apis]
    lea rdi, [r15+0x600080]
    mov ecx, 35
linked_import:
    stosq
    add rax, 5
    loop linked_import
    add rax, 5
    mov [r15+0x600040], rax
    add rax, 5
    mov [r15+0x600048], rax
    call init_handles
.endif
    call main_slot
    xor eax, eax
    jmp linked_done
linked_failed:
    mov eax, 1
linked_done:
    add rsp, 40
    pop r15
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret
.ifndef LINUX
startup:
    lea r15, [rip+entry]
    sub r15, 0x401000
    sub rsp, 40
    call init_handles
    call main_slot
    xor ecx, ecx
    call qword ptr [r15+0x600098]
init_handles:
    sub rsp, 40
    mov ecx, -10
    call qword ptr [r15+0x600080]
    mov [r15+0x600400], rax
    mov ecx, -11
    call qword ptr [r15+0x600080]
    mov [r15+0x600408], rax
    mov ecx, -12
    call qword ptr [r15+0x600080]
    mov [r15+0x600410], rax
    call qword ptr [r15+0x6000a0]
    mov [r15+0x600470], rax
    add rsp, 40
    ret

read_input:
    mov rax, [r15+0x6004b0]
    test rax, rax
    jnz empty_write
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 64
    cmp byte ptr [r15+0x600428], 0
    jne read_done
    mov rcx, [r15+0x600400]
    lea rdx, [r15+0x600418]
    call qword ptr [r15+0x6000d0]
    test eax, eax
    jnz console_read
read_loop:
    mov rcx, [r15+0x600400]
    mov edx, [r15+0x600420]
    mov r8d, 1048576
    sub r8d, edx
    jz trap
    lea rdx, [r15+rdx+0x610000]
    lea r9, [r15+0x600418]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600088]
    test eax, eax
    jnz read_count
    cmp byte ptr [r15+0x6004b8], 0
    jne file_error
    cmp byte ptr [r15+0x600490], 8
    je file_error
    jmp read_done
read_count:
    mov eax, [r15+0x600418]
    add [r15+0x600420], eax
    test eax, eax
    jnz read_loop
    jmp read_done
console_read:
    mov rcx, [r15+0x600400]
    lea rdx, [r15+0x1900000]
    mov r8d, 16384
    lea r9, [r15+0x600418]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x6000e8]
    test eax, eax
    jz file_error
    mov r9d, [r15+0x600418]
    test r9d, r9d
    jz read_done
    lea r8, [r15+0x1900000]
    cmp word ptr [r8], 26
    je read_done
    mov ecx, 65001
    mov edx, 128
    mov eax, [r15+0x600420]
    mov r10d, 1048575
    sub r10d, eax
    jz trap
    lea rax, [r15+rax+0x610000]
    mov [rsp+32], rax
    mov [rsp+40], r10
    mov qword ptr [rsp+48], 0
    mov qword ptr [rsp+56], 0
    call qword ptr [r15+0x6000f0]
    test eax, eax
    jz trap
    add [r15+0x600420], eax
    jmp console_read
.endif
read_done:
    mov byte ptr [r15+0x600428], 1
    mov eax, [r15+0x600420]
    shl rax, 32
    add rax, 0x610000
    leave
    ret

byte_at:
    mov rax, [rsp+16]
    mov ecx, eax
    shr rax, 32
    mov rdx, [rsp+8]
    cmp rdx, rax
    jae absent
    add rcx, r15
    movzx eax, byte ptr [rcx+rdx]
    ret
absent:
    mov rax, -1
    ret

slice:
    mov rax, [rsp+24]
    mov ecx, eax
    shr rax, 32
    mov rdx, [rsp+8]
    cmp rdx, rax
    ja trap
    mov r8, [rsp+16]
    cmp r8, rdx
    ja trap
    lea r9, [r15+rcx]
    cmp rdx, rax
    je check_start
    mov r10b, [r9+rdx]
    and r10b, 192
    cmp r10b, 128
    je trap
check_start:
    cmp r8, rax
    je bounds_ok
    mov r10b, [r9+r8]
    and r10b, 192
    cmp r10b, 128
    je trap
bounds_ok:
    sub rdx, r8
    jb trap
    lea rax, [rcx+r8]
    shl rdx, 32
    or rax, rdx
    ret

equal:
    mov rcx, [rsp+16]
    mov rdx, [rsp+8]
    mov r8d, ecx
    mov r9d, edx
    add r8, r15
    add r9, r15
    shr rcx, 32
    shr rdx, 32
    xor eax, eax
    cmp rcx, rdx
    jne unequal
compare_loop:
    test rcx, rcx
    jz same
    dec rcx
    mov dl, [r8+rcx]
    cmp dl, [r9+rcx]
    je compare_loop
unequal:
    ret
same:
    inc eax
    ret

# Two million bounded 64-bit words, zero-initialized by the loader.
load:
    mov rcx, [rsp+8]
    cmp rcx, 2097152
    jae trap
    mov rax, [r15+rcx*8+0x800000]
    ret
store:
    mov rcx, [rsp+16]
    cmp rcx, 2097152
    jae trap
    mov rax, [rsp+8]
    mov [r15+rcx*8+0x800000], rax
    ret
flush:
    cmp qword ptr [r15+0x600480], 0
    je pack_image
    call open_destination
pack_image:
    mov r8, [rsp+8]
    cmp r8, 1048576
    ja trap
    xor ecx, ecx
pack:
    cmp rcx, r8
    je packed
    mov al, [r15+rcx*8+0x800000]
    mov [r15+rcx+0x1800000], al
    inc rcx
    jmp pack
packed:
    lea rdx, [r15+0x1800000]
    cmp byte ptr [r15+0x6004e0], 1
    je run_program
    cmp byte ptr [r15+0x600490], 8
    je replace_source
    jmp write

print_text:
    mov r8, [rsp+8]
    mov edx, r8d
    add rdx, r15
    shr r8, 32
    jmp write
print_bool:
    lea rdx, [rip+yes]
    mov r8d, 4
    cmp qword ptr [rsp+8], 0
    jne write
    lea rdx, [rip+no]
    inc r8d
    jmp write
newline:
    lea rdx, [rip+lf]
    mov r8d, 1
    jmp write
print_int:
    mov rax, [rsp+8]
    mov r10d, 0x600460
    mov r9d, 10
    test rax, rax
    jns decimal
    neg rax
decimal:
    xor edx, edx
    div r9
    add dl, 48
    dec r10
    mov [r15+r10], dl
    test rax, rax
    jnz decimal
    cmp qword ptr [rsp+8], 0
    jge positive
    dec r10
    mov byte ptr [r15+r10], 45
positive:
    mov edx, r10d
    mov r8d, 0x600460
    sub r8d, edx
    add rdx, r15
.ifdef LINUX
    jmp write
.else
write:
    test r8, r8
    jz empty_write
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 64
    mov [rsp+48], r8
    mov [rsp+56], rdx
    mov rcx, [r15+0x600408]
    lea rdx, [r15+0x600418]
    call qword ptr [r15+0x6000d0]
    test eax, eax
    jnz console_write
    mov r8, [rsp+48]
    mov rdx, [rsp+56]
    mov rcx, [r15+0x600408]
    lea r9, [r15+0x600418]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600090]
    test eax, eax
    jz exit_error
    mov eax, [r15+0x600418]
    cmp rax, [rsp+48]
    jne exit_error
    leave
empty_write:
    ret
console_write:
    mov ecx, 65001
    mov edx, 8
    mov r8, [rsp+56]
    mov r9, [rsp+48]
    lea rax, [r15+0x1900000]
    mov [rsp+32], rax
    mov qword ptr [rsp+40], 1048576
    call qword ptr [r15+0x6000d8]
    test eax, eax
    jz exit_error
    mov r8d, eax
    mov rcx, [r15+0x600408]
    lea rdx, [r15+0x1900000]
    lea r9, [r15+0x600418]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x6000e0]
    test eax, eax
    jz exit_error
    leave
    ret

.endif
stderr_on:
    mov rax, [r15+0x600408]
    mov [r15+0x600488], rax
    mov rax, [r15+0x600410]
    mov [r15+0x600408], rax
    ret
stderr_off:
    mov rax, [r15+0x600488]
    mov [r15+0x600408], rax
    ret

fail:
    mov rax, [r15+0x600410]
    mov [r15+0x600408], rax
    # Map the combined cursor to the last file starting at or before it.
    mov rcx, [r15+0x6004d0]
    test rcx, rcx
    jz fail_path
    mov rdx, [rsp+16]
    shl rcx, 4
find_unit:
    sub rcx, 16
    mov rax, [r15+rcx+0x1000400]
    cmp rax, rdx
    jbe found_unit
    test rcx, rcx
    jnz find_unit
    jmp fail_path
found_unit:
    mov [r15+0x6004d8], rax
    mov rax, [r15+rcx+0x1000408]
    mov edx, eax
    cmp edx, 0x610000
    jb fail_path
    mov rcx, rax
    shr rcx, 32
    add rcx, rdx
    cmp rcx, 0x710000
    ja fail_path
    mov [r15+0x6004c8], rax
fail_path:
    call walk_diagnostic
    lea rdx, [rip+prefix]
    mov r8d, 14
    call write
    mov rax, [rsp+16]
    sub rax, [r15+0x6004d8]
    push rax
    call print_int
    add rsp, 8
    lea rdx, [rip+colon]
    mov r8d, 2
    call write
    push qword ptr [rsp+8]
    call print_text
    add rsp, 8
    mov r9, [rsp+16]
    mov eax, [r15+0x600420]
    cmp r9, rax
    ja end_diagnostic
    mov r8d, 1
    mov edx, 1
    mov rcx, [r15+0x6004d8]
position_loop:
    cmp rcx, r9
    jae report_position
    mov al, [r15+rcx+0x610000]
    inc rcx
    cmp al, 10
    jne next_column
    inc r8d
    mov edx, 1
    jmp position_loop
next_column:
    and al, 192
    cmp al, 128
    je position_loop
    inc edx
    jmp position_loop
report_position:
    push rdx
    push r8
    lea rdx, [rip+line_label]
    mov r8d, 7
    call write
    call print_int
    add rsp, 8
    lea rdx, [rip+column_label]
    mov r8d, 9
    call write
    call print_int
    add rsp, 8
    lea rdx, [rip+close_label]
    mov r8d, 1
    call write
end_diagnostic:
    call newline
    jmp exit_error
trap:
    mov rax, [r15+0x600410]
    mov [r15+0x600408], rax
    lea rdx, [rip+panic_msg]
    mov r8d, 14
    call write
.ifdef LINUX
    jmp exit_error
.else
exit_error:
    and rsp, -16
    sub rsp, 32
    mov ecx, 1
    call qword ptr [r15+0x600098]
.endif
yes: .ascii "true"
no: .ascii "false"
lf: .byte 10
prefix: .ascii "error at byte "
colon: .ascii ": "
line_label: .ascii " (line "
column_label: .ascii ", column "
close_label: .ascii ")"
panic_msg: .ascii "runtime error\n"

# Encode a Unicode scalar into a short UTF-8 buffer, last byte first.
print_char:
    mov eax, [rsp+8]
    lea rdx, [r15+0x600464]
    mov r8d, 1
    cmp eax, 128
    jb char_done
    mov r9d, 192
    mov ecx, 1
    cmp eax, 2048
    jb char_more
    mov r9d, 224
    inc ecx
    cmp eax, 65536
    jb char_more
    mov r9d, 240
    inc ecx
char_more:
    mov r10d, eax
    and r10d, 63
    or r10d, 128
    mov [rdx], r10b
    dec rdx
    inc r8d
    shr eax, 6
    dec ecx
    jnz char_more
    or eax, r9d
char_done:
    mov [rdx], al
    jmp write

# Arguments are text and byte index. Return scalar in RAX and next index in RDX.
next_char:
    mov r8, [rsp+16]
    mov ecx, r8d
    add rcx, r15
    shr r8, 32
    mov rdx, [rsp+8]
    cmp rdx, r8
    jae absent
    call decode_scalar
    test eax, eax
    js trap
    ret
invalid_scalar:
    mov eax, -1
    ret
decode_scalar:
    movzx eax, byte ptr [rcx+rdx]
    inc rdx
    cmp eax, 128
    jb decoded
    cmp eax, 194
    jb invalid_scalar
    mov r9d, 1
    mov r10d, 31
    cmp eax, 224
    jb decode_more
    inc r9d
    shr r10d, 1
    cmp eax, 240
    jb decode_more
    cmp eax, 244
    ja invalid_scalar
    inc r9d
    shr r10d, 1
decode_more:
    and eax, r10d
decode_loop:
    cmp rdx, r8
    jae invalid_scalar
    movzx r11d, byte ptr [rcx+rdx]
    sub r11d, 128
    cmp r11d, 63
    ja invalid_scalar
    shl eax, 6
    or eax, r11d
    inc rdx
    dec r9d
    jnz decode_loop
    cmp eax, 0x10ffff
    ja invalid_scalar
    cmp eax, 0xd800
    jb check_short
    cmp eax, 0xdfff
    jbe invalid_scalar
check_short:
    cmp r10d, 7
    jne check_three
    cmp eax, 65536
    jb invalid_scalar
check_three:
    cmp r10d, 15
    jne decoded
    cmp eax, 2048
    jb invalid_scalar
decoded:
    ret

# Keep successful strings alive in a bounded arena. Read one extra byte to
# distinguish an exact fit from truncation. Failed reads never advance the cursor.
overwrite_text:
    mov eax, 3
    jmp text_open
append_text:
    mov eax, 2
    jmp text_open
create_text:
    mov eax, 1
    jmp text_open
read_text:
    xor eax, eax
text_open:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 112
    mov [rsp+80], r12
    mov [rsp+88], r13
    mov [rsp+96], r14
    mov [rsp+104], eax
    mov r8, [rbp+16]
    test eax, eax
    cmovnz r8, [rbp+24] # All write modes take contents after the path.
    mov edx, r8d
    add rdx, r15
    shr r8, 32
    test r8, r8
    jz text_failed
    cmp r8, 4095
    ja text_failed
    xor ecx, ecx
text_path:
    mov al, [rdx+rcx]
    test al, al
    jz text_failed
    mov [r15+rcx+0x740000], al
    inc rcx
    cmp rcx, r8
    jb text_path
    mov byte ptr [r15+rcx+0x740000], 0
.ifdef LINUX
    lea rdi, [r15+0x740000]
    xor esi, esi
    cmp dword ptr [rsp+104], 0
    je text_linux_open
    mov esi, 1025 # O_WRONLY | O_APPEND
    cmp dword ptr [rsp+104], 2
    je text_linux_open
    mov esi, 513 # O_WRONLY | O_TRUNC
    cmp dword ptr [rsp+104], 3
    je text_linux_open
    mov esi, 193 # O_WRONLY | O_CREAT | O_EXCL
    mov edx, 384 # 0600
text_linux_open:
    mov eax, 2
    syscall
    test rax, rax
    js text_failed
.else
    mov ecx, 65001
    mov edx, 8
    lea r8, [r15+0x740000]
    mov r9d, -1
    lea rax, [r15+0x741000]
    mov [rsp+32], rax
    mov qword ptr [rsp+40], 4096
    call qword ptr [r15+0x6000d8]
    test eax, eax
    jz text_failed
    lea rcx, [r15+0x741000]
    mov edx, 0x80000000
    mov r8d, 1
    xor r9d, r9d
    mov qword ptr [rsp+32], 3
    cmp dword ptr [rsp+104], 0
    je text_windows_open
    mov edx, 4 # FILE_APPEND_DATA with OPEN_EXISTING
    cmp dword ptr [rsp+104], 2
    je text_windows_open
    mov edx, 0x40000000
    mov qword ptr [rsp+32], 5 # TRUNCATE_EXISTING
    cmp dword ptr [rsp+104], 3
    je text_windows_open
    mov qword ptr [rsp+32], 1 # CREATE_NEW
text_windows_open:
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je text_failed
.endif
    mov r12, rax
    xor r13d, r13d
    cmp dword ptr [rsp+104], 0
    je text_begin_read
    mov r14d, [rbp+20]
text_write:
    cmp r13, r14
    je text_close
    mov edx, [rbp+16]
    add rdx, r15
    add rdx, r13
    mov r8d, r14d
    sub r8d, r13d
.ifdef LINUX
    mov rdi, r12
    mov rsi, rdx
    mov edx, r8d
    mov eax, 1
    syscall
    cmp rax, -4
    je text_write
.else
    mov rcx, r12
    lea r9, [rsp+64]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600090]
    test eax, eax
    jz text_io_error
    mov eax, [rsp+64]
.endif
    test rax, rax
    jle text_io_error
    add r13, rax
    jmp text_write
text_begin_read:
    mov r14d, 0x1000000
    sub r14d, [r15+0x6004a0]
    cmp r14d, 0x100000
    jbe text_read
    mov r14d, 0x100000
text_read:
    mov edx, [r15+0x6004a0]
    add rdx, r13
    lea rdx, [r15+rdx+0x2800000]
    mov r8d, r14d
    sub r8d, r13d
    inc r8d
.ifdef LINUX
    mov rdi, r12
    mov rsi, rdx
    mov edx, r8d
    xor eax, eax
    syscall
    cmp rax, -4
    je text_read
    test rax, rax
    js text_io_error
.else
    mov rcx, r12
    lea r9, [rsp+64]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600088]
    test eax, eax
    jz text_io_error
    mov eax, [rsp+64]
.endif
    test eax, eax
    jz text_close
    add r13, rax
    cmp r13, r14
    jbe text_read
text_io_error:
    mov r13, -1
text_close:
.ifdef LINUX
    mov rdi, r12
    mov eax, 3
    syscall
    test eax, eax
    jnz text_failed
.else
    mov rcx, r12
    call qword ptr [r15+0x6000f8]
    test eax, eax
    jz text_failed
.endif
    test r13, r13
    js text_failed
    cmp dword ptr [rsp+104], 0
    je text_begin_validate
    mov rax, r13
    xor r10d, r10d
    jmp text_return
text_begin_validate:
    mov r8, r13
    mov ecx, [r15+0x6004a0]
    lea rcx, [r15+rcx+0x2800000]
    xor edx, edx
text_validate:
    cmp rdx, r8
    je text_ok
    call decode_scalar
    test eax, eax
    js text_failed
    jmp text_validate
text_ok:
    add [r15+0x6004a0], r13d
    sub rcx, r15
    mov rax, r13
    shl rax, 32
    or rax, rcx
    xor r10d, r10d
    jmp text_return
text_failed:
    xor eax, eax
    mov r10d, 100
text_return:
    mov r12, [rsp+80]
    mov r13, [rsp+88]
    mov r14, [rsp+96]
    leave
    ret

# A list descriptor lives in its owner's frame. Its allocation grows
# geometrically. Only scalar payloads are supported by this runtime.
.ifndef LINUX
append_item:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 48
    mov r9, [rbp+24]
    mov rax, [r9]
    cmp rax, [r9+8]
    jb append_ready
    mov rcx, [r15+0x600470]
    xor edx, edx
    mov r8, [r9+16]
    test r8, r8
    jnz append_grow
    mov qword ptr [r9+8], 4
    mov r8d, 32
    call qword ptr [r15+0x6000a8]
    jmp append_allocated
append_grow:
    cmp rax, 0x10000000
    jae trap
    add rax, rax
    mov [r9+8], rax
    lea r9, [rax*8]
    call qword ptr [r15+0x6000b0]
append_allocated:
    test rax, rax
    jz trap
    mov r9, [rbp+24]
    mov [r9+16], rax
    mov rax, [r9]
append_ready:
    mov rcx, [r9+16]
    mov rdx, [rbp+16]
    mov [rcx+rax*8], rdx
    inc qword ptr [r9]
    leave
    ret
free_list:
    mov r8, [rsp+8]
    test r8, r8
    jz empty_list
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 32
    mov rcx, [r15+0x600470]
    xor edx, edx
    call qword ptr [r15+0x6000b8]
    leave
empty_list:
    ret

# The Win32 command line is UTF-16. Tokenize into a private 64 KiB buffer
# so paths never pass through a console code page. Preserve quoted spaces.
command:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 80
    cmp byte ptr [r15+0x6004b8], 0
    jne walk_request
    call qword ptr [r15+0x6000c0]
    mov r8, rax
    lea r9, [r15+0x720000]
    xor ecx, ecx
    xor r10d, r10d
    xor r11d, r11d
arg_next:
    movzx eax, word ptr [r8]
    add r8, 2
    test eax, eax
    jz args_end
    test r10d, r10d
    jnz arg_start
    cmp eax, 32
    je arg_break
    cmp eax, 9
    je arg_break
arg_start:
    test r11d, r11d
    jnz arg_byte
    cmp ecx, 31
    jae usage
    mov [r15+rcx*8+0x600500], r9
    inc ecx
    inc r11d
arg_byte:
    cmp eax, 34
    jne arg_copy
    xor r10d, 1
    jmp arg_next
arg_copy:
    mov [r9], ax
    add r9, 2
    jmp arg_next
arg_break:
    test r11d, r11d
    jz arg_next
    mov word ptr [r9], 0
    add r9, 2
    xor r11d, r11d
    jmp arg_next
args_end:
    mov word ptr [r9], 0
    test r10d, r10d
    jnz usage
    xor eax, eax
    cmp ecx, 1
    je command_end
    mov rdx, [r15+0x600508]
    cmp ecx, 2
    jne command_file
    cmp word ptr [rdx], 118
    jne usage
    lea r8, [rip+version_word]
    call word_is
    mov eax, 3
    jmp command_end
command_file:
    cmp word ptr [rdx], 103
    jne command_init
    cmp ecx, 4
    ja usage
    lea r8, [rip+get_word]
    call word_is
    mov rax, [r15+0x600510]
    mov [r15+0x600560], rax
    mov byte ptr [r15+0x600490], 21
    lea rcx, [rip+get_dot]
    jmp walk_root
get_dot: .short 46,0
command_init:
    cmp word ptr [rdx], 105
    jne format_command
    cmp ecx, 3
    jne usage
    lea r8, [rip+init_word]
    call word_is
    lea rax, [rip+manifest_name]
    mov [r15+0x600480], rax
    mov byte ptr [r15+0x600490], 16
    mov r8, [r15+0x600510]
    jmp encode_argument
manifest_name: .short 112,97,114,109,97,110,117,46,109,111,100,0
format_command:
    cmp word ptr [rdx], 100
    jne try_fmt
    cmp word ptr [rdx+2], 111
    jne check_command
    cmp ecx, 4
    ja usage
    lea r8, [rip+doc_word]
    call word_is
    mov rax, [r15+0x600510]
    mov [r15+0x600560], rax
    mov byte ptr [r15+0x600490], 24
    jmp open_input
try_fmt:
    cmp word ptr [rdx], 102
    jne check_command
    lea r8, [rip+fmt_word]
    call word_is
    mov byte ptr [r15+0x600490], 6
    cmp ecx, 3
    je open_input
    cmp ecx, 5
    je output_flag
    cmp ecx, 4
    jne usage
    mov rdx, [r15+0x600518]
    cmp word ptr [rdx+2], 119
    jne format_check
    lea r8, [rip+write_flag]
    call word_is
    mov byte ptr [r15+0x600490], 8
    jmp open_input
format_check:
    lea r8, [rip+check_flag]
    call word_is
    mov byte ptr [r15+0x600490], 7
    jmp open_input
check_command:
    cmp ecx, 3
    jne command_build
    cmp word ptr [rdx], 100
    jne verify_command
    lea r8, [rip+digest_word]
    call word_is
    mov byte ptr [r15+0x600490], 20
    jmp open_input
verify_command:
    cmp word ptr [rdx], 118
    jne run_command
    lea r8, [rip+verify_word]
    call word_is
    mov byte ptr [r15+0x600490], 17
    jmp open_input
run_command:
    cmp word ptr [rdx], 114
    jne check_source
    lea r8, [rip+run_word]
    call word_is
    mov byte ptr [r15+0x6004e0], 1
    mov byte ptr [r15+0x600490], 1
    jmp open_input
check_source:
    lea r8, [rip+check_word]
    call word_is
    mov qword ptr [r15+0x600480], 0
    mov byte ptr [r15+0x600490], 2
    jmp open_input
command_build:
    cmp rcx, 7
    jb default_target
    test ecx, 1
    jz usage
    mov rdx, [r15+0x600528]
    cmp word ptr [rdx], 45
    jne usage
    cmp word ptr [rdx+2], 45
    jne usage
    cmp word ptr [rdx+4], 116
    je link_target
    sub ecx, 5
    cmp ecx, 24
    ja usage
    lea rax, [r15+0x600528]
    mov [r15+0x6005f8], rax
    mov [r15+0x1000370], rcx
    jmp target_done
link_target:
    sub ecx, 7
    jz explicit_target
    cmp ecx, 24
    ja usage
    lea rax, [r15+0x600538]
    mov [r15+0x6005f8], rax
    mov [r15+0x1000370], rcx
explicit_target:
    mov rdx, [r15+0x600528]
    lea r8, [rip+target_word]
    call word_is
    mov rdx, [r15+0x600530]
    cmp word ptr [rdx], 0
    je usage
    xor ecx, ecx
copy_target:
    movzx eax, word ptr [rdx+rcx*2]
    test eax, eax
    jz target_done
    cmp ecx, 15
    jae usage
    mov [r15+rcx*8+0x1000118], rax
    inc ecx
    jmp copy_target
target_done:
    mov rdx, [r15+0x600508]
    mov ecx, 5
default_target:
    cmp ecx, 5
    jne usage
    cmp word ptr [rdx], 116
    jne normal_build
    lea r8, [rip+test_word]
    mov byte ptr [r15+0x600490], 5
    jmp command_output
normal_build:
    mov byte ptr [r15+0x600490], 1
    lea r8, [rip+build_word]
command_output:
    call word_is
output_flag:
    mov rdx, [r15+0x600518]
    lea r8, [rip+output_word]
    call word_is
    mov rdx, [r15+0x600520]
    mov [r15+0x600480], rdx
    cmp byte ptr [r15+0x600490], 6
    je open_input
    cmp qword ptr [r15+0x1000118], 108
    je open_input
    # windows-x64-obj has a suffix at index 11. The compiler validates
    # the full name before writing any output.
    cmp qword ptr [r15+0x1000170], 45
    je open_input
    xor ecx, ecx
extension_scan:
    cmp word ptr [rdx+rcx*2], 0
    je extension_check
    inc ecx
    jmp extension_scan
extension_check:
    cmp ecx, 4
    jbe usage
    lea rdx, [rdx+rcx*2-8]
    lea r8, [rip+exe_word]
    call word_is
open_input:
    mov rcx, [r15+0x600510]
    # Keep the startup stdin handle for an exact UTF-16 "-".
    cmp word ptr [rcx], 45
    jne open_source_file
    cmp word ptr [rcx+2], 0
    jne open_source_file
    cmp byte ptr [r15+0x600490], 8
    je usage
    jmp input_ready
open_source_file:
    cmp byte ptr [r15+0x600490], 6
    je source_ready
format_input:
    call qword ptr [r15+0x600100] # GetFileAttributesW
    mov rcx, [r15+0x600510]
    cmp byte ptr [r15+0x600490], 6
    ja require_regular
    cmp byte ptr [r15+0x6004b8], 0
    jne require_regular
    test eax, 16
    jz source_ready
require_regular:
    test eax, 0x400 # reparse point
    jnz file_error
    test eax, 16
    jnz walk_root
    cmp byte ptr [r15+0x600490], 8
    jne source_ready
    test eax, 1
    jnz file_error
source_ready:
    mov edx, 0x80000000
    mov r8d, 1
    xor r9d, r9d
    mov qword ptr [rsp+32], 3
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je file_error
    mov [r15+0x600400], rax
input_ready:
    movzx eax, byte ptr [r15+0x600490]
    cmp eax, 24
    jne input_mode_ready
    mov byte ptr [r15+0x6004b8], 24
input_mode_ready:
    cmp qword ptr [r15+0x6005f8], 0
    je link_ready
    cmp eax, 1
    jne usage
    mov byte ptr [r15+0x6004b8], 27
    mov qword ptr [r15+0x1000340], 1
link_ready:
    test eax, eax
    jnz command_end
    mov eax, 1
    cmp qword ptr [r15+0x600480], 0
    jne command_end
    inc eax
command_end:
    leave
    ret
word_is:
    movzx eax, byte ptr [r8]
    cmp ax, [rdx]
    jne usage
    add rdx, 2
    inc r8
    test eax, eax
    jne word_is
    ret
usage:
    mov eax, 4
    leave
    ret

# 64 frames hold a search handle, path prefix length and WIN32_FIND_DATAW.
# Keep the native path in UTF-16 and return a UTF-8 view to Parmanu.
walk_root:
    cmp qword ptr [r15+0x6005f8], 0
    je walk_mode
    cmp byte ptr [r15+0x600490], 1
    jne usage
    mov qword ptr [r15+0x1000340], 1
walk_mode:
    cmp byte ptr [r15+0x6004b8], 0
    jne file_error
    lea rdx, [r15+0x750000]
    mov [r15+0x600510], rdx
    xor r8d, r8d
walk_root_copy:
    cmp r8d, 4095
    ja file_error
    mov ax, [rcx+r8*2]
    mov [rdx+r8*2], ax
    inc r8d
    test ax, ax
    jnz walk_root_copy
    movzx eax, byte ptr [r15+0x600490]
    mov [r15+0x6004b8], al
    cmp eax, 7
    jae walk_formatter
    add eax, 10
    jmp command_end
walk_formatter:
    add eax, 2
    jmp command_end
walk_request:
    mov rax, [r15+0x6004b0]
    mov [r15+0x6004c8], rax
    mov qword ptr [r15+0x6004b0], 0
    mov eax, [r15+0x1000200]
    cmp eax, 10
    jae get_request
    mov rdx, [r15+0x6004c0]
    cmp eax, 5
    je package_input
    lea r9, [r15+rdx+0x780000]
    lea rcx, [r15+0x750000]
    cmp eax, 1
    je walk_enter
    test edx, edx
    jz file_error
    sub r9, 8192
    mov [rsp+64], r9
    cmp eax, 2
    je walk_next
    cmp eax, 3
    jne walk_close
    mov qword ptr [r15+0x600420], 0
    mov byte ptr [r15+0x600428], 0
    jmp format_input
walk_close:
    mov rcx, [r15+0x600400]
    cmp rcx, -1
    je walk_done
    call qword ptr [r15+0x6000f8]
    test eax, eax
    jz file_error
walk_done:
    xor eax, eax
    jmp command_end
walk_enter:
    cmp edx, 0x80000
    jae file_error
    mov [rsp+64], r9
    xor edx, edx
walk_prefix:
    inc edx
    cmp word ptr [rcx+rdx*2-2], 0
    jne walk_prefix
    mov word ptr [rcx+rdx*2-2], 92
    mov dword ptr [rcx+rdx*2], 42
    mov [r9+8], rdx
    lea rdx, [r9+16]
    call qword ptr [r15+0x600120] # FindFirstFileW
    mov r9, [rsp+64]
    mov [r9], rax
    add qword ptr [r15+0x6004c0], 8192
    cmp rax, -1
    jne walk_first
    call qword ptr [r15+0x600138]
    cmp eax, 2 # No matches
    jne file_error
    jmp walk_done
walk_first:
    mov byte ptr [r9+640], 1
    jmp walk_done
walk_next:
    mov r9, [rsp+64]
    mov rcx, [r9]
    cmp rcx, -1
    je walk_leave
    cmp byte ptr [r9+640], 0
    jne walk_entry
    lea rdx, [r9+16]
    call qword ptr [r15+0x600128] # FindNextFileW
    mov r9, [rsp+64]
    test eax, eax
    jnz walk_entry
    call qword ptr [r15+0x600138]
    cmp eax, 18 # ERROR_NO_MORE_FILES
    jne file_error
    mov r9, [rsp+64]
    mov rcx, [r9]
    call qword ptr [r15+0x600130] # FindClose
    test eax, eax
    jz file_error
walk_leave:
    mov r9, [rsp+64]
    mov rcx, [r9+8]
    lea rdx, [r15+0x750000]
    mov word ptr [rdx+rcx*2-2], 0
    sub qword ptr [r15+0x6004c0], 8192
    jmp walk_done
walk_entry:
    mov byte ptr [r9+640], 0
    test dword ptr [r9+16], 0x400
    jz walk_regular_entry
    cmp qword ptr [r15+0x10002a8], 0
    jne file_error
    cmp byte ptr [r15+0x6004b8], 20
    je file_error
    jmp walk_next
walk_regular_entry:
    # Preserve the enumerated file size for bounded archive reads.
    mov eax, [r9+44]
    shl rax, 32
    mov edx, [r9+48]
    or rax, rdx
    mov [r15+0x1000318], rax
    lea r8, [r15+0x750000]
    mov rcx, [r9+8]
    lea rdx, [r9+60]
walk_name:
    cmp ecx, 4095
    ja file_error
    mov ax, [rdx]
    add rdx, 2
    mov [r8+rcx*2], ax
    inc ecx
    test ax, ax
    jnz walk_name
encode_argument:
    lea rax, [r15+0x760000]
    mov [rsp+32], rax
    mov qword ptr [rsp+40], 16384
    mov qword ptr [rsp+48], 0
    mov qword ptr [rsp+56], 0
    mov ecx, 65001
    mov edx, 128
    mov r9d, -1
    call qword ptr [r15+0x6000f0]
    test eax, eax
    jz file_error
    dec eax
    shl rax, 32
    or rax, 0x760000
    mov [r15+0x6004b0], rax
    mov eax, 16
    cmp byte ptr [r15+0x600490], 16
    je command_end
    mov r9, [rsp+64]
    mov eax, 1
    test dword ptr [r9+16], 16
    jnz command_end
    inc eax
    jmp command_end
# Pack first, then create a private sibling. Never delete a pre-existing temp.
replace_source:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 80
    mov [rsp+56], r8d
    mov rcx, [r15+0x600400]
    call qword ptr [r15+0x6000f8]
    mov qword ptr [r15+0x600400], -1
    test eax, eax
    jz file_error
    mov rdx, [r15+0x600510]
    lea rcx, [r15+0x740000]
    xor r8d, r8d
copy_format_path:
    cmp r8d, 4095
    ja file_error
    mov ax, [rdx+r8*2]
    test ax, ax
    jz format_suffix
    cmp ax, 58
    jne format_char
    cmp r8d, 1 # Disallow alternate data streams.
    jne file_error
format_char:
    mov [rcx+r8*2], ax
    inc r8d
    jmp copy_format_path
format_suffix:
    mov rax, 0x0070006d0074002e # .tmp
    mov [rcx+r8*2], rax
    mov word ptr [rcx+r8*2+8], 0
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+32], 1 # CREATE_NEW
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je file_error
    mov [rsp+64], rax
    mov rcx, rax
    lea rdx, [r15+0x1800000]
    mov r8d, [rsp+56]
    lea r9, [rsp+72]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600090]
    test eax, eax
    jz format_abort
    mov eax, [rsp+72]
    cmp eax, [rsp+56]
    jne format_abort
    mov rcx, [rsp+64]
    call qword ptr [r15+0x600118] # FlushFileBuffers
    test eax, eax
    jz format_abort
    mov rcx, [rsp+64]
    call qword ptr [r15+0x6000f8]
    test eax, eax
    jz format_remove
    lea rcx, [r15+0x740000]
    mov rdx, [r15+0x600510]
    mov r8d, 1 # MOVEFILE_REPLACE_EXISTING, no cross-volume copy
    call qword ptr [r15+0x600108]
    test eax, eax
    jz format_remove
    leave
    ret
format_abort:
    mov rcx, [rsp+64]
    call qword ptr [r15+0x6000f8]
format_remove:
    lea rcx, [r15+0x740000]
    call qword ptr [r15+0x600110]
    jmp file_error
# Host-only run. This path terminates the driver after waiting for the child.
# CREATE_NEW prevents a stale path from being opened or deleted on collision.
run_program:
    and rsp, -16
    sub rsp, 240
    mov r12d, r8d
    lea r13, [r15+0x740000]
    mov ecx, 4096
    mov rdx, r13
    call qword ptr [r15+0x600140] # GetTempPathW
    test eax, eax
    jz run_failed
    cmp eax, 4070
    ja run_failed
    lea r14, [r13+rax*2]
    lea rdx, [rip+run_prefix]
run_prefix_copy:
    movzx eax, byte ptr [rdx]
    test eax, eax
    jz run_pid
    mov [r14], ax
    add r14, 2
    inc rdx
    jmp run_prefix_copy
run_pid:
    call qword ptr [r15+0x600148] # GetCurrentProcessId
    mov ecx, 8
run_digits:
    mov edx, eax
    and edx, 15
    add edx, 97
    mov [r14], dx
    add r14, 2
    shr eax, 4
    dec ecx
    jnz run_digits
    mov rax, 0x006500780065002e # .exe
    mov [r14], rax
    mov word ptr [r14+8], 0
    mov rcx, r13
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+32], 1
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je run_failed
    mov r14, rax
    mov rcx, rax
    lea rdx, [r15+0x1800000]
    mov r8d, r12d
    lea r9, [rsp+80]
    mov qword ptr [rsp+32], 0 # Synchronous WriteFile has no OVERLAPPED.
    call qword ptr [r15+0x600090]
    mov ebx, eax
    mov rcx, r14
    call qword ptr [r15+0x6000f8]
    test eax, eax
    jz run_remove_error
    test ebx, ebx
    jz run_remove_error
    cmp [rsp+80], r12d
    jne run_remove_error
    # STARTUPINFOW and PROCESS_INFORMATION. Inherit the caller's streams.
    lea rdi, [rsp+96]
    xor eax, eax
    mov ecx, 16
    rep stosq
    mov dword ptr [rsp+96], 104
    mov dword ptr [rsp+156], 256 # STARTF_USESTDHANDLES
    mov ecx, -10
    call qword ptr [r15+0x600080]
    mov [rsp+176], rax
    mov rax, [r15+0x600408]
    mov [rsp+184], rax
    mov rax, [r15+0x600410]
    mov [rsp+192], rax
    mov rcx, r13
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+32], 1
    mov qword ptr [rsp+40], 0
    mov qword ptr [rsp+48], 0
    mov qword ptr [rsp+56], 0
    lea rax, [rsp+96]
    mov [rsp+64], rax
    lea rax, [rsp+208]
    mov [rsp+72], rax
    call qword ptr [r15+0x600150] # CreateProcessW with explicit application path
    test eax, eax
    jz run_remove_error
    mov rcx, [rsp+216]
    call qword ptr [r15+0x6000f8]
    mov rcx, [rsp+208]
    mov edx, -1
    call qword ptr [r15+0x600158]
    test eax, eax
    jnz run_remove_error
    mov rcx, [rsp+208]
    lea rdx, [rsp+84]
    call qword ptr [r15+0x600160]
    mov ebx, eax
    mov rcx, [rsp+208]
    call qword ptr [r15+0x6000f8]
    test ebx, ebx
    jz run_remove_error
    mov rcx, r13
    call qword ptr [r15+0x600110]
    test eax, eax
    jz run_failed
    mov ecx, [rsp+84]
    call qword ptr [r15+0x600098]
run_remove_error:
    mov rcx, r13
    call qword ptr [r15+0x600110]
run_failed:
    mov rax, [r15+0x600410]
    mov [r15+0x600408], rax
    lea rdx, [rip+run_error]
    mov r8d, 19
    call write
    jmp exit_error
run_prefix: .asciz "parmanu-run-"
open_destination:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 64
    mov rcx, [r15+0x600480]
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+32], 2
    # Manifests, formatter and ELF output paths must always be fresh.
    cmp byte ptr [r15+0x600490], 16
    je fresh_destination
    cmp byte ptr [r15+0x600490], 6
    je fresh_destination
    cmp qword ptr [r15+0x1000118], 108
    jne create_destination
fresh_destination:
    mov qword ptr [rsp+32], 1
create_destination:
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je file_error
    mov [r15+0x600408], rax
    leave
    ret
.endif

# Request 5 repacks the sorted source bytes and paths into the input buffer.
# Clear the staging words before image emission, including header padding.
package_input:
    # Keep normal directory mode until the complete package is in memory.
    cmp qword ptr [r15+0x6005f8], 0
    je package_map
    mov byte ptr [r15+0x6004b8], 27
package_map:
    mov rcx, [r15+0x1000210]
    cmp rcx, 512
    ja file_error
    mov [r15+0x6004d0], rcx
    mov r8, [r15+0x1000218]
    cmp r8, 1048576
    jae file_error
    shl rcx, 4
    mov rax, [r15+rcx+0x1000400] # Last boundary excludes the path strings.
    cmp rax, r8
    ja file_error
    mov [r15+0x600420], rax
    mov byte ptr [r15+0x600428], 1
    mov qword ptr [r15+0x6004c8], 0
    xor ecx, ecx
package_byte:
    cmp rcx, r8
    jae command_end
    mov al, [r15+rcx*8+0x800000]
    mov [r15+rcx+0x610000], al
    mov qword ptr [r15+rcx*8+0x800000], 0
    inc rcx
    jmp package_byte
walk_diagnostic:
    mov rax, [r15+0x6004c8]
    test rax, rax
    jz walk_silent
    push rax
    call print_text
    add rsp, 8
    lea rdx, [rip+colon]
    mov r8d, 2
    call write
walk_silent:
    ret
file_error:
    mov rax, [r15+0x600410]
    mov [r15+0x600408], rax
    call walk_diagnostic
    lea rdx, [rip+open_error]
    mov r8d, 17
    call write
    jmp exit_error
check_word: .asciz "check"
run_word: .asciz "run"
run_error: .ascii "cannot run program\n"
init_word: .asciz "init"
fmt_word: .asciz "fmt"
check_flag: .asciz "--check"
write_flag: .asciz "-w"
build_word: .asciz "build"
test_word: .asciz "test"
verify_word: .asciz "verify-lock"
digest_word: .asciz "digest"
get_word: .asciz "get"
doc_word: .asciz "doc"
version_word: .asciz "version"
output_word: .asciz "-o"
target_word: .asciz "--target"
exe_word: .asciz ".exe"
open_error: .ascii "cannot open file\n"
.include "get-x64.s"

# Parent frame record: OS handle or mapping, worker trampoline, argument,
# and kernel thread ID. The parent skips the inline five-byte worker jump.
start_task:
    mov rcx, [rsp+8]
    mov rax, [rsp]
    mov [rcx+8], rax
    add qword ptr [rsp], 5
.ifdef LINUX
    xor edi, edi
    mov esi, 0x800000
    mov edx, 3
    mov r10d, 0x22
    mov r8, -1
    xor r9d, r9d
    mov eax, 9
    syscall
    test rax, rax
    js trap
    mov r9, [rsp+8]
    mov [r9], rax
    lea rsi, [rax+0x800000]
    lea rdx, [r9+24]
    mov r10, rdx
    # VM, FS, FILES, SIGHAND, THREAD, SYSVSEM, PARENT_SETTID, CHILD_CLEARTID.
    mov edi, 0x350f00
    mov eax, 56
    syscall
    test rax, rax
    js trap
    jz task_child
    ret
task_child:
    push qword ptr [r9+16]
    call qword ptr [r9+8]
    xor edi, edi
    mov eax, 60
    syscall
    ud2
join_task:
    mov r9, [rsp+8]
    lea rdi, [r9+24]
task_wait:
    mov edx, [rdi]
    test edx, edx
    jz task_reclaim
    xor esi, esi
    xor r10d, r10d
    mov eax, 202
    syscall
    test rax, rax
    jns task_wait
    cmp eax, -11
    je task_wait
    cmp eax, -4
    je task_wait
    jmp trap
task_reclaim:
    mov rdi, [r9]
    mov esi, 0x800000
    mov eax, 11
    syscall
    test rax, rax
    jnz trap
    ret
.else
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 48
    mov [rcx+24], r15 # Windows does not need the Linux kernel TID slot.
    mov r9, rcx
    lea r8, [rip+task_child]
    xor edx, edx
    xor ecx, ecx
    mov [rsp+32], rcx
    mov [rsp+40], rcx
    call qword ptr [r15+0x600190]
    test rax, rax
    jz trap
    mov rcx, [rbp+16]
    mov [rcx], rax
    leave
    ret
task_child:
    push r15
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    mov r15, [rcx+24]
    push qword ptr [rcx+16]
    call qword ptr [rcx+8]
    add rsp, 8
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop r15
    xor eax, eax
    ret
join_task:
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 32
    mov rcx, [rbp+16]
    mov rcx, [rcx]
    mov edx, -1
    call qword ptr [r15+0x600158]
    test eax, eax
    jnz trap
    mov rcx, [rbp+16]
    mov rcx, [rcx]
    call qword ptr [r15+0x6000f8]
    test eax, eax
    jz trap
    leave
    ret
.endif

# Fixed-point formatting. A negative precision means six fractional
# digits with trailing zeroes removed. Round using the default SSE mode.
print_double:
    mov r9, [rsp+16]
    mov rax, r9
    btr rax, 63
    movq xmm0, rax
    mov r11, [rsp+8]
    test r11, r11
    jns precision_ready
    mov r11d, 6
precision_ready:
    mov ecx, r11d
    mov eax, 1
scale_start:
    test ecx, ecx
    jz scaled
    imul rax, rax, 10
    dec ecx
    jmp scale_start
scaled:
    cvtsi2sd xmm1, rax
    mulsd xmm0, xmm1
    cvtsd2si rax, xmm0
    test rax, rax
    js trap
    lea r10, [r15+0x600600]
    mov ecx, 10
    xor r8d, r8d
fraction_digits:
    test r11d, r11d
    jz fraction_end
    xor edx, edx
    div rcx
    dec r11d
    cmp qword ptr [rsp+8], 0
    jge fraction_write
    test r8d, r8d
    jnz fraction_write
    test dl, dl
    jz fraction_digits
fraction_write:
    add dl, 48
    dec r10
    mov [r10], dl
    inc r8d
    jmp fraction_digits
fraction_end:
    test r8d, r8d
    jz whole_digits
    dec r10
    mov byte ptr [r10], 46
    inc r8d
whole_digits:
    xor edx, edx
    div rcx
    add dl, 48
    dec r10
    mov [r10], dl
    inc r8d
    test rax, rax
    jnz whole_digits
    test r9, r9
    jns double_done
    dec r10
    mov byte ptr [r10], 45
    inc r8d
double_done:
    mov rdx, r10
    jmp write

# Header: lock and waiter count, count with closed bit, head, capacity.
# Operations 0/1 try, 2/3 wait, 4 closes, 5 cancels and 6 reads cancellation.
channel_try:
    xor r11d, r11d
channel_reserve:
    mov r8, [rsp+24]
    mov ecx, 1
    xchg [r8], ecx
    test ecx, ecx
    jnz channel_busy
    sub [r8+4], r11d
    mov r9d, [r8+8]
    mov rcx, [r8+16]
    mov eax, [rsp+8]
    cmp eax, 4
    je channel_close
    cmp eax, 5
    je channel_cancel
    cmp eax, 6
    je channel_cancelled
    test al, 1
    jnz channel_receive
    test r9d, r9d
    js channel_unavailable
    cmp r9, [r8+24]
    jae channel_unavailable
    add rcx, r9
    cmp rcx, [r8+24]
    jb channel_send
    sub rcx, [r8+24]
channel_send:
    mov rax, [rsp+16]
    mov [r8+rcx*8+32], rax
    inc dword ptr [r8+8]
    mov eax, 1
    jmp channel_changed
channel_receive:
    test r9d, 0x3fffffff
    jz channel_unavailable
    mov rax, [r8+rcx*8+32]
    inc rcx
    cmp rcx, [r8+24]
    jb channel_advance
    xor ecx, ecx
channel_advance:
    mov [r8+16], rcx
    dec dword ptr [r8+8]
    mov edx, 1
    jmp channel_changed
channel_cancelled:
    mov eax, r9d
    shr eax, 30
    and eax, 1
    mov dword ptr [r8], 0
    ret
channel_cancel:
    # Discard all pending scalar messages and mark closed and cancelled.
    mov dword ptr [r8+8], 0xc0000000
    jmp channel_changed
channel_close:
    or dword ptr [r8+8], 0x80000000
channel_changed:
    cmp dword ptr [r8+4], 0
    mov dword ptr [r8], 0
    je channel_done
    push rax
    push rdx
.ifdef LINUX
    lea rdi, [r8+8]
    mov esi, 1
    mov edx, 0x7fffffff
    mov eax, 202
    syscall
    test rax, rax
    js trap
.else
    lea rcx, [r8+8]
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 32
    call qword ptr [r15+0x600048]
    leave
.endif
    pop rdx
    pop rax
channel_done:
    ret
channel_busy:
    cmp dword ptr [rsp+8], 2
    jb channel_miss
    pause
    jmp channel_reserve
channel_unavailable:
    test r9d, r9d
    js channel_release
    cmp eax, 2
    jb channel_release
    # Register under the lock. The OS checks the observed count before
    # parking so a change between unlock and sleep cannot be missed.
    inc dword ptr [r8+4]
    mov dword ptr [r8], 0
.ifdef LINUX
    lea rdi, [r8+8]
    xor esi, esi
    mov edx, r9d
    xor r10d, r10d
    mov eax, 202
    syscall
    test rax, rax
    jns channel_retry
    cmp eax, -11
    je channel_retry
    cmp eax, -4
    jne trap
.else
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 48
    mov [rsp+32], r9d
    lea rcx, [r8+8]
    lea rdx, [rsp+32]
    mov r8d, 4
    mov r9d, -1
    call qword ptr [r15+0x600040]
    leave
    test eax, eax
    jz trap
.endif
channel_retry:
    mov r11d, 1
    jmp channel_reserve
channel_release:
    mov dword ptr [r8], 0
channel_miss:
    xor eax, eax
    xor edx, edx
    ret
