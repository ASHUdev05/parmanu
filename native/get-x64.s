# Host operations for get and doc. Paths are supplied as UTF-8
# words at 1070000. Tabs separate arguments on Linux and rename operands.
get_request:
    cmp byte ptr [r15+0x6004b8], 24
    jne installer_request
    cmp eax, 13
    je get_allowed
    cmp eax, 11
    jbe get_allowed
    jmp file_error
installer_request:
    cmp byte ptr [r15+0x6004b8], 27
    je get_allowed
    cmp byte ptr [r15+0x6004b8], 21
    jne file_error
get_allowed:
    mov r10d, eax
    cmp eax, 11
    jbe get_argument
    lea rdi, [r15+0x730000]
    xor ecx, ecx
get_pack:
    cmp ecx, 8191
    jae file_error
    mov al, [r15+rcx*8+0x800000+1070000*8]
    mov [rdi+rcx], al
    inc ecx
    test al, al
    jnz get_pack
    cmp r10d, 19
    jne get_dispatch
    mov rsi, rdi
    lea rdi, [r15+0x718000]
    mov edx, 0x718000
    jmp get_view
get_argument:
    mov edx, 0x710000
    cmp eax, 10
    je get_arg_ready
    mov edx, 0x714000
get_arg_ready:
    lea rdi, [r15+rdx]
.ifdef LINUX
    mov r9, [r15+0x600500]
    cmp byte ptr [r15+0x6004b8], 27
    jne regular_arg
    mov rsi, [r9+40]
    cmp eax, 10
    je get_length_start
    mov rcx, [r15+0x1000368]
    cmp rcx, [r15+0x1000370]
    jae file_error
    mov rsi, [r15+0x6005f8]
    mov rsi, [rsi+rcx*8]
    jmp get_length_start
regular_arg:
    mov rsi, [r9+rax*8-56]
get_length_start:
    test rsi, rsi
    jz get_empty
    xor ecx, ecx
get_length:
    cmp ecx, 4095
    jae file_error
    inc ecx
    cmp byte ptr [rsi+rcx-1], 0
    jne get_length
.else
    cmp byte ptr [r15+0x6004b8], 27
    jne regular_arg
    mov r8, [r15+0x600520]
    cmp eax, 10
    je get_encode
    mov rcx, [r15+0x1000368]
    cmp rcx, [r15+0x1000370]
    jae file_error
    mov r8, [r15+0x6005f8]
    mov r8, [r8+rcx*8]
    jmp get_encode
regular_arg:
    mov r8, [r15+0x600560]
    cmp eax, 10
    je get_encode
    mov r8, [r15+0x600518]
    test r8, r8
    jz get_empty
get_encode:
    mov [rsp+32], rdi
    mov qword ptr [rsp+40], 4096
    mov qword ptr [rsp+48], 0
    mov qword ptr [rsp+56], 0
    mov ecx, 65001
    mov edx, 128
    mov r9d, -1
    call qword ptr [r15+0x6000f0]
    test eax, eax
    jz file_error
    mov ecx, eax
    mov rsi, rdi
    mov rdx, rdi
    sub rdx, r15
.endif
get_view:
    mov eax, ecx
    rep movsb
    dec eax
    shl rax, 32
    or rax, rdx
    mov [r15+0x6004b0], rax
    jmp get_success
get_empty:
    mov [r15+0x6004b0], rdx
    jmp get_success
get_body:
    mov r8, [r15+0x1000300]
    cmp r8, 897152
    ja file_error
    xor ecx, ecx
    lea rdx, [r15+0x1800000]
get_bytes:
    cmp rcx, r8
    je get_packed
    mov al, [r15+rcx*8+0x800000+1200000*8]
    mov [rdx+rcx], al
    inc ecx
    jmp get_bytes
get_packed:
    ret
get_dispatch:
.ifdef LINUX
    cmp r10d, 20
    jne get_linux
    cmp ecx, 4095
    ja file_error
    mov rsi, rdi
    lea rdi, [r15+0x750000]
    rep movsb
    jmp get_success
get_linux:
    cmp r10d, 16
    je get_git
    cmp r10d, 13
    je get_write
    cmp r10d, 14
    je get_move
    cmp r10d, 15
    je get_move
    mov eax, 87
    cmp r10d, 17
    je get_syscall
    mov eax, 84
    cmp r10d, 18
    je get_syscall
    mov eax, 83
    mov esi, 448
get_syscall:
    syscall
    test rax, rax
    sete al
    movzx eax, al
    ret
get_move:
    mov rsi, rdi
get_second:
    inc rsi
    cmp byte ptr [rsi], 0
    je file_error
    cmp byte ptr [rsi], 9
    jne get_second
    mov byte ptr [rsi], 0
    inc rsi
    cmp r10d, 15
    je get_replace
    mov r10, rsi
    mov rsi, rdi
    mov rdi, -100
    mov rdx, -100
    mov r8d, 1
    mov eax, 316 # renameat2, RENAME_NOREPLACE
    cmp byte ptr [r15+0x6004b8], 27
    jne get_syscall
    # Publish the executable exclusively even on WSL mounts without renameat2.
    xor r8d, r8d
    mov eax, 265 # linkat
    jmp get_syscall
get_replace:
    mov eax, 82
    jmp get_syscall
get_write:
    mov eax, 2
    mov esi, 193
    mov edx, 384
    syscall
    test rax, rax
    js get_failure
    mov rdi, rax
    call get_body
    mov rsi, rdx
    mov rdx, r8
get_write_loop:
    test rdx, rdx
    jz get_close
    mov eax, 1
    syscall
    cmp rax, -4
    je get_write_loop
    test rax, rax
    jle get_close
    add rsi, rax
    sub rdx, rax
    jmp get_write_loop
get_close:
    mov eax, 3
    syscall
    or rax, rdx
    jnz get_failure
    jmp get_success
get_git:
    sub rsp, 288
    lea rax, [rip+get_git_path]
    mov [rsp], rax
    mov [rsp+8], rdi
    mov ecx, 2
get_split:
    mov al, [rdi]
    test al, al
    jz get_fork
    inc rdi
    cmp al, 9
    jne get_split
    mov byte ptr [rdi-1], 0
    cmp ecx, 32
    jae file_error
    mov [rsp+rcx*8], rdi
    inc ecx
    jmp get_split
get_fork:
    mov qword ptr [rsp+rcx*8], 0
    mov eax, 57
    syscall
    test rax, rax
    js get_wait_failed
    jz get_child
    mov rdi, rax
get_wait:
    mov rsi, rsp
    xor edx, edx
    xor r10d, r10d
    mov eax, 61
    syscall
    cmp rax, -4
    je get_wait
    test rax, rax
    js get_wait_failed
    cmp dword ptr [rsp], 0
    jne get_wait_failed
    add rsp, 288
    jmp get_success
get_wait_failed:
    add rsp, 288
    jmp get_failure
get_child:
    mov rdx, [r15+0x600500]
    mov rcx, [rdx]
    lea rdx, [rdx+rcx*8+16]
    mov rsi, rsp
    lea rdi, [rip+get_git_path]
    mov eax, 59
    syscall
    mov edi, 127
    jmp terminate
get_git_path: .asciz "/usr/bin/env"
get_failure:
    xor eax, eax
    ret
get_success:
    mov eax, 1
    ret
.else
.include "get-windows.s"
.endif
