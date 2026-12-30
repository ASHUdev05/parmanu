# Linux x86-64 syscall ABI. Preserve the same internal offsets as the PE backend.
startup:
    lea r15, [rip+entry]
    sub r15, 0x401000
    mov [r15+0x600500], rsp
    mov qword ptr [r15+0x600408], 1
    mov qword ptr [r15+0x600410], 2
    call main_slot
    xor edi, edi
    jmp terminate
exit_error:
    mov edi, 1
terminate:
    mov eax, 60
    syscall
    ud2

read_input:
    push rbp
    mov rbp, rsp
    cmp byte ptr [r15+0x600428], 0
    jne read_done
read_loop:
    mov edi, [r15+0x600400]
    mov esi, [r15+0x600420]
    mov edx, 1048576
    sub edx, esi
    jz trap
    lea rsi, [r15+rsi+0x610000]
    xor eax, eax
    syscall
    cmp rax, -4
    je read_loop
    test rax, rax
    js file_error
    jz read_done
    add [r15+0x600420], eax
    jmp read_loop

write:
    mov rsi, rdx
    mov rdx, r8
    mov edi, [r15+0x600408]
write_more:
    test rdx, rdx
    jz written
    mov eax, 1
    syscall
    cmp rax, -4
    je write_more
    test rax, rax
    jle exit_error
    add rsi, rax
    sub rdx, rax
    jmp write_more
written:
    ret

# Store the mapping length before the payload for mremap and munmap.
append_item:
    mov r9, [rsp+16]
    mov rax, [r9]
    cmp rax, [r9+8]
    jb append_ready
    test rax, rax
    jnz append_grow
    mov qword ptr [r9+8], 4
    xor edi, edi
    mov esi, 40
    mov edx, 3
    mov r10d, 34
    mov r8, -1
    xor r9d, r9d
    mov eax, 9
    syscall
    jmp append_allocated
append_grow:
    cmp rax, 0x10000000
    jae trap
    add rax, rax
    mov [r9+8], rax
    mov rdi, [r9+16]
    sub rdi, 8
    mov rsi, [rdi]
    lea rdx, [rax*8+8]
    mov r10d, 1
    mov eax, 25
    syscall
append_allocated:
    test rax, rax
    js trap
    mov r9, [rsp+16]
    mov rcx, [r9+8]
    lea rcx, [rcx*8+8]
    mov [rax], rcx
    add rax, 8
    mov [r9+16], rax
    mov rax, [r9]
append_ready:
    mov rcx, [r9+16]
    mov rdx, [rsp+8]
    mov [rcx+rax*8], rdx
    inc qword ptr [r9]
    ret
free_list:
    mov rdi, [rsp+8]
    test rdi, rdi
    jz empty_list
    sub rdi, 8
    mov rsi, [rdi]
    mov eax, 11
    syscall
    test eax, eax
    js trap
empty_list:
    ret

# Linux supplies argc and an array of NUL-terminated byte strings at entry.
command:
    mov qword ptr [r15+0x1000110], 1
    mov r9, [r15+0x600500]
    mov rcx, [r9]
    xor eax, eax
    cmp rcx, 1
    je command_end
    mov rsi, [r9+16]
    cmp rcx, 2
    jne command_file
    lea rdi, [rip+version_word]
    call word_is
    mov eax, 3
    ret
command_file:
    cmp byte ptr [rsi], 102
    jne check_command
    lea rdi, [rip+fmt_word]
    call word_is
    mov r8d, 6
    cmp rcx, 3
    je open_input
    cmp rcx, 5
    je output_flag
    cmp rcx, 4
    jne usage
    mov rsi, [r9+32]
    lea rdi, [rip+check_flag]
    call word_is
    mov r8d, 7
    jmp open_input
check_command:
    mov r8d, 2
    cmp rcx, 3
    jne command_build
    lea rdi, [rip+check_word]
    call word_is
    jmp open_input
command_build:
    cmp rcx, 7
    jne default_target
    mov rsi, [r9+48]
    lea rdi, [rip+target_word]
    call word_is
    mov rsi, [r9+56]
    cmp byte ptr [rsi], 0
    je usage
    xor ecx, ecx
copy_target:
    movzx eax, byte ptr [rsi+rcx]
    test eax, eax
    jz target_done
    cmp ecx, 15
    jae usage
    mov [r15+rcx*8+0x1000118], rax
    inc ecx
    jmp copy_target
target_done:
    mov rsi, [r9+16]
    mov ecx, 5
default_target:
    cmp rcx, 5
    jne usage
    mov r8d, 1
    lea rdi, [rip+build_word]
    cmp byte ptr [rsi], 116
    jne command_output
    mov r8d, 5
    lea rdi, [rip+test_word]
command_output:
    call word_is
output_flag:
    mov [r15+0x600490], r8b
    mov rsi, [r9+32]
    lea rdi, [rip+output_word]
    call word_is
    mov rax, [r9+40]
    mov [r15+0x600480], rax
open_input:
    mov rdi, [r9+24]
    # Only a lone "-" keeps the default descriptor 0.
    cmp byte ptr [rdi], 45
    jne open_source_file
    cmp byte ptr [rdi+1], 0
    je input_ready
open_source_file:
    xor esi, esi
    mov eax, 2
    syscall
    test rax, rax
    js file_error
    mov [r15+0x600400], rax
input_ready:
    mov eax, r8d
command_end:
    ret
word_is:
    mov al, [rdi]
    cmp al, [rsi]
    jne bad_word
    inc rsi
    inc rdi
    test al, al
    jne word_is
    ret
bad_word:
    add rsp, 8
usage:
    mov eax, 4
    ret
open_destination:
    mov rdi, [r15+0x600480]
    mov esi, 193  # O_WRONLY | O_CREAT | O_EXCL
    mov edx, 493  # 0755 before umask
    cmp byte ptr [r15+0x600490], 6
    jne destination_mode
    mov edx, 384  # Formatted source is private and non-executable.
destination_mode:
    mov eax, 2
    syscall
    test rax, rax
    js file_error
    mov [r15+0x600408], rax
    ret
