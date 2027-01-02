# Convert a path or a fully quoted Git command line. The compiler rejects
# embedded quotes and control characters before building the command.
    mov ecx, 65001
    mov edx, 8
    mov r8, rdi
    mov r9d, -1
    lea rdi, [r15+0x734000]
    mov [rsp+32], rdi
    mov qword ptr [rsp+40], 8192
    call qword ptr [r15+0x6000d8]
    test eax, eax
    jz file_error
    mov rcx, rdi
    xor edx, edx
    mov r10d, [r15+0x1000200]
    cmp r10d, 12
    je get_mkdir
    cmp r10d, 13
    je get_write
    cmp r10d, 16
    je get_git
    cmp r10d, 17
    je get_remove
    cmp r10d, 18
    je get_rmdir
    cmp r10d, 20
    je get_root
    mov rdx, rcx
get_second:
    add rdx, 2
    cmp word ptr [rdx], 0
    je file_error
    cmp word ptr [rdx], 9
    jne get_second
    mov word ptr [rdx], 0
    add rdx, 2
    lea r8d, [r10-14]
    call qword ptr [r15+0x600108]
    jmp get_bool
get_root:
    cmp eax, 4095
    ja file_error
    mov ecx, eax
    mov rsi, rdi
    lea rdi, [r15+0x750000]
    rep movsw
    jmp get_success
get_mkdir:
    call qword ptr [r15+0x600168]
    jmp get_bool
get_rmdir:
    call qword ptr [r15+0x600170]
    jmp get_bool
get_remove:
    # Git marks its private object files read-only on Windows.
    mov edx, 128
    call qword ptr [r15+0x600178]
    mov rcx, rdi
    call qword ptr [r15+0x600110]
    jmp get_bool
get_write:
    mov edx, 0x40000000
    xor r8d, r8d
    xor r9d, r9d
    mov qword ptr [rsp+32], 1
    mov qword ptr [rsp+40], 128
    mov qword ptr [rsp+48], 0
    call qword ptr [r15+0x6000c8]
    cmp rax, -1
    je get_failure
    mov rdi, rax
    call get_body
    mov rcx, rdi
    lea r9, [rsp+64]
    mov qword ptr [rsp+32], 0
    call qword ptr [r15+0x600090]
    mov esi, eax
    mov rcx, rdi
    call qword ptr [r15+0x6000f8]
    test esi, esi
    jz get_failure
    mov edx, [rsp+64]
    cmp edx, [r15+0x1000300]
    jne get_failure
    jmp get_bool
get_git:
    # Use the explicit PATH, not the default CreateProcess search of cwd.
    lea rcx, [rip+get_path_key]
    lea rdx, [r15+0x1900000]
    mov r8d, 32768
    call qword ptr [r15+0x600180]
    test eax, eax
    jz get_failure
    cmp eax, 32768
    jae get_failure
    lea rcx, [r15+0x1900000]
    lea rdx, [rip+get_git_name]
    lea rax, [rip+link_tool]
    cmp byte ptr [r15+0x6004b8], 27
    cmove rdx, rax
    xor r8d, r8d
    mov r9d, 4096
    lea rsi, [r15+0x740000]
    mov [rsp+32], rsi
    mov qword ptr [rsp+40], 0
    call qword ptr [r15+0x600188]
    test eax, eax
    jz get_failure
    cmp eax, 4096
    jae get_failure
    sub rsp, 256
    lea rdi, [rsp+96]
    xor eax, eax
    mov ecx, 16
    rep stosq
    mov dword ptr [rsp+96], 104
    mov rcx, rsi
    lea rdx, [r15+0x734000]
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
    call qword ptr [r15+0x600150]
    test eax, eax
    jz get_failure
    mov rcx, [rsp+216]
    call qword ptr [r15+0x6000f8]
    mov rcx, [rsp+208]
    mov edx, -1
    call qword ptr [r15+0x600158]
    test eax, eax
    jnz get_failure
    mov rcx, [rsp+208]
    lea rdx, [rsp+84]
    call qword ptr [r15+0x600160]
    mov esi, eax
    mov rcx, [rsp+208]
    call qword ptr [r15+0x6000f8]
    test esi, esi
    jz get_failure
    cmp dword ptr [rsp+84], 0
    jne get_failure
get_success:
    mov eax, 1
    jmp command_end
get_failure:
    xor eax, eax
    jmp command_end
get_bool:
    test eax, eax
    setne al
    movzx eax, al
    jmp command_end
get_path_key: .short 80,65,84,72,0
get_git_name: .short 103,105,116,46,101,120,101,0
link_tool: .short 122,105,103,46,101,120,101,0
