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
    mov eax, 231
    syscall
    ud2

read_input:
    mov rax, [r15+0x6004b0]
    test rax, rax
    jnz written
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
    cmp byte ptr [r15+0x6004b8], 0
    jne walk_request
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
    cmp byte ptr [rsi], 103
    jne command_init
    cmp rcx, 4
    ja usage
    lea rdi, [rip+get_word]
    call word_is
    mov word ptr [r15+0x750000], 46
    mov byte ptr [r15+0x6004b8], 21
    mov eax, 23
    ret
command_init:
    cmp byte ptr [rsi], 105
    jne format_command
    cmp rcx, 3
    jne usage
    lea rdi, [rip+init_word]
    call word_is
    lea rax, [rip+manifest_name]
    mov [r15+0x600480], rax
    mov byte ptr [r15+0x600490], 6  # Fresh non-executable output.
    mov rsi, [r9+24]
    xor eax, eax
module_argument:
    mov dl, [rsi+rax]
    test dl, dl
    jz module_ready
    cmp eax, 255
    jae usage
    mov [r15+rax+0x760000], dl
    inc eax
    jmp module_argument
module_ready:
    shl rax, 32
    or rax, 0x760000
    mov [r15+0x6004b0], rax
    mov eax, 16
    ret
manifest_name: .asciz "parmanu.mod"
format_command:
    cmp byte ptr [rsi], 100
    jne try_fmt
    cmp byte ptr [rsi+1], 111
    jne check_command
    cmp rcx, 4
    ja usage
    lea rdi, [rip+doc_word]
    call word_is
    mov r8d, 24
    jmp open_input
try_fmt:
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
    cmp byte ptr [rsi], 45
    jne usage
    cmp byte ptr [rsi+1], 119
    jne format_check
    lea rdi, [rip+write_flag]
    call word_is
    mov r8d, 8
    mov byte ptr [r15+0x600490], 8
    jmp open_input
format_check:
    lea rdi, [rip+check_flag]
    call word_is
    mov r8d, 7
    jmp open_input
check_command:
    mov r8d, 2
    cmp rcx, 3
    jne command_build
    cmp byte ptr [rsi], 100
    jne verify_command
    lea rdi, [rip+digest_word]
    call word_is
    mov r8d, 20
    jmp open_input
verify_command:
    cmp byte ptr [rsi], 118
    jne run_command
    lea rdi, [rip+verify_word]
    call word_is
    mov r8d, 17
    jmp open_input
run_command:
    cmp byte ptr [rsi], 114
    jne check_source
    lea rdi, [rip+run_word]
    call word_is
    mov byte ptr [r15+0x6004e0], 1
    mov r8d, 1
    jmp open_input
check_source:
    lea rdi, [rip+check_word]
    call word_is
    jmp open_input
command_build:
    cmp rcx, 7
    jb default_target
    test ecx, 1
    jz usage
    mov rsi, [r9+48]
    cmp byte ptr [rsi], 45
    jne usage
    cmp byte ptr [rsi+1], 45
    jne usage
    cmp byte ptr [rsi+2], 116
    je link_target
    sub ecx, 5
    cmp ecx, 24
    ja usage
    lea rax, [r9+48]
    mov [r15+0x6005f8], rax
    mov [r15+0x1000370], rcx
    jmp target_done
link_target:
    sub ecx, 7
    jz explicit_target
    cmp ecx, 24
    ja usage
    lea rax, [r9+64]
    mov [r15+0x6005f8], rax
    mov [r15+0x1000370], rcx
explicit_target:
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
    jne open_source_file
    cmp r8d, 8
    je usage
    jmp input_ready
open_source_file:
    xor esi, esi
    mov [r15+0x600498], rdi
    cmp r8d, 6
    jbe source_ready
format_input:
    mov esi, 0x20800 # O_NOFOLLOW | O_NONBLOCK
source_ready:
    or esi, 0x80000 # O_CLOEXEC
    mov eax, 2
    syscall
    test rax, rax
    js file_error
    mov [r15+0x600400], rax
    cmp r8d, 6
    je input_ready
format_stat:
    mov rdi, rax
    lea rsi, [r15+0x742000]
    mov eax, 5 # fstat
    syscall
    test eax, eax
    jnz file_error
    mov eax, [rsi+24]
    and eax, 0xf000
    cmp eax, 0x4000
    je walk_root
    cmp r8d, 6
    ja require_regular
    cmp byte ptr [r15+0x6004b8], 0
    je input_ready
require_regular:
    cmp eax, 0x8000
    jne file_error
    cmp r8d, 8
    jne input_ready
    test dword ptr [rsi+24], 0x92 # At least one write bit must be set.
    jz file_error
    cmp qword ptr [rsi+16], 1
    jne file_error
input_ready:
    mov eax, r8d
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
command_end:
    ret

# Directory command state is separate from the input and formatter buffers.
# Each of 64 frames holds fd, prefix length, cursor, limit and getdents64 data.
walk_root:
    cmp qword ptr [r15+0x6005f8], 0
    je walk_mode
    cmp r8d, 1
    jne usage
    mov qword ptr [r15+0x1000340], 1
walk_mode:
    cmp byte ptr [r15+0x6004b8], 0
    jne file_error
    mov eax, 3
    syscall
    mov rsi, [r15+0x600498]
    lea rdi, [r15+0x750000]
    mov [r15+0x600498], rdi
    xor ecx, ecx
walk_root_copy:
    cmp ecx, 4095
    ja file_error
    mov al, [rsi+rcx]
    mov [rdi+rcx], al
    inc ecx
    test al, al
    jnz walk_root_copy
    mov [r15+0x6004b8], r8b
    cmp r8d, 7
    jae walk_formatter
    lea eax, [r8+10]
    ret
walk_formatter:
    lea eax, [r8+2]
    ret
walk_request:
    mov rax, [r15+0x6004b0]
    mov [r15+0x6004c8], rax
    mov rax, [r15+0x1000200]
    mov qword ptr [r15+0x6004b0], 0
    cmp eax, 10
    jae get_request
    cmp eax, 5
    je package_input
    lea r9, [r15+0x750000]
    mov r10, [r15+0x6004c0]
    lea r8, [r15+r10+0x780000]
    cmp eax, 1
    je walk_enter
    test r10, r10
    jz file_error
    sub r8, 8192
    cmp eax, 2
    je walk_next
    cmp eax, 3
    jne walk_close
    mov rdi, r9
    movzx r8d, byte ptr [r15+0x6004b8]
    mov qword ptr [r15+0x600420], 0
    mov byte ptr [r15+0x600428], 0
    jmp format_input
walk_close:
    mov rdi, [r15+0x600400]
    mov eax, 3
    syscall
    test eax, eax
    jnz file_error
    ret
walk_enter:
    cmp r10, 0x80000
    jae file_error
    mov rdi, r9
    mov esi, 0x30000 # O_DIRECTORY | O_NOFOLLOW
    mov eax, 2
    syscall
    test rax, rax
    js file_error
    mov [r8], rax
    xor ecx, ecx
walk_prefix:
    inc ecx
    cmp byte ptr [r9+rcx-1], 0
    jne walk_prefix
    mov byte ptr [r9+rcx-1], 47
    mov [r8+8], rcx
    mov qword ptr [r8+16], 0
    mov qword ptr [r8+24], 0
    add qword ptr [r15+0x6004c0], 8192
    mov eax, 1
    ret
walk_next:
    mov rcx, [r8+16]
    cmp rcx, [r8+24]
    jb walk_entry
    mov rdi, [r8]
    lea rsi, [r8+32]
    mov edx, 8160
    mov eax, 217
    syscall
    cmp rax, -4
    je walk_next
    test rax, rax
    js file_error
    jz walk_leave
    mov [r8+24], rax
    xor ecx, ecx
walk_entry:
    lea rsi, [r8+rcx+32]
    movzx eax, word ptr [rsi+16]
    add rcx, rax
    mov [r8+16], rcx
    mov rcx, [r8+8]
    add rsi, 19
walk_name:
    cmp ecx, 4095
    ja file_error
    mov al, [rsi]
    inc rsi
    mov [r9+rcx], al
    inc ecx
    test al, al
    jnz walk_name
    dec ecx
    shl rcx, 32
    or rcx, 0x750000
    mov [r15+0x6004b0], rcx
    # lstat also works on filesystems returning DT_UNKNOWN.
    mov rdi, r9
    lea rsi, [r15+0x742000]
    mov eax, 6
    syscall
    test eax, eax
    jnz file_error
    mov eax, [rsi+24]
    and eax, 0xf000
    cmp eax, 0x4000
    je walk_directory
    cmp eax, 0x8000
    je walk_regular_entry
    cmp qword ptr [r15+0x10002a8], 0
    jne file_error
    cmp byte ptr [r15+0x6004b8], 20
    je file_error
    jmp walk_next
walk_regular_entry:
    mov rax, [rsi+48]
    mov [r15+0x1000318], rax
    mov eax, 2
    ret
walk_directory:
    mov eax, 1
    ret
walk_leave:
    # Restore this directory's name so a later package scan can re-enter it.
    mov rcx, [r8+8]
    mov byte ptr [r9+rcx-1], 0
    sub qword ptr [r15+0x6004c0], 8192
    mov eax, 3
    syscall
    test eax, eax
    jnz file_error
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
# A sibling guarantees same-filesystem rename. Only clean up our own creation.
replace_source:
    mov r9, [r15+0x600498]
    lea rdi, [r15+0x740000]
    xor ecx, ecx
copy_format_path:
    cmp ecx, 4091
    ja file_error
    mov al, [r9+rcx]
    test al, al
    jz format_suffix
    mov [rdi+rcx], al
    inc ecx
    jmp copy_format_path
format_suffix:
    mov dword ptr [rdi+rcx], 0x706d742e # .tmp
    mov byte ptr [rdi+rcx+4], 0
    mov esi, 193
    mov edx, 384
    mov eax, 2
    syscall
    test rax, rax
    js file_error
    mov rdi, rax
    lea rsi, [r15+0x1800000]
    mov rdx, r8
format_write:
    test rdx, rdx
    jz format_mode
    mov eax, 1
    syscall
    cmp rax, -4
    je format_write
    test rax, rax
    jle format_abort
    add rsi, rax
    sub rdx, rax
    jmp format_write
format_mode:
    mov esi, [r15+0x742018]
    and esi, 511
    mov eax, 91 # fchmod
    syscall
    test eax, eax
    jnz format_abort
    mov eax, 74 # fsync
    syscall
    test eax, eax
    jnz format_abort
    mov eax, 3
    syscall
    test eax, eax
    jnz format_remove
    lea rdi, [r15+0x740000]
    mov rsi, r9
    mov eax, 82 # rename
    syscall
    test eax, eax
    jnz format_remove
    ret
format_abort:
    mov eax, 3
    syscall
format_remove:
    lea rdi, [r15+0x740000]
    mov eax, 87
    syscall
    jmp file_error
# A run creates a private executable, waits for the child, then unlinks it.
# Use an exclusive create even though the randomly chosen name is unlikely
# to exist. Never clean up a path unless this process created it.
run_program:
    mov r12, r8
    lea r13, [r15+0x740000]
    lea rsi, [rip+run_prefix]
    mov rdi, r13
    mov ecx, 17
    rep movsb
    mov eax, 318 # getrandom
    mov esi, 8
    xor edx, edx
    syscall
    cmp rax, 8
    jne run_failed
    mov rax, [rdi]
    mov ecx, 16
run_digits:
    mov edx, eax
    and edx, 15
    add edx, 97
    mov [rdi], dl
    inc rdi
    shr rax, 4
    dec ecx
    jnz run_digits
    mov byte ptr [rdi], 0
    mov rdi, r13
    mov esi, 193
    mov edx, 448 # 0700
    mov eax, 2
    syscall
    test rax, rax
    js run_failed
    mov rdi, rax
    lea rsi, [r15+0x1800000]
    mov rdx, r12
run_write:
    mov eax, 1
    syscall
    cmp rax, -4
    je run_write
    test rax, rax
    jle run_close_error
    add rsi, rax
    sub rdx, rax
    jnz run_write
    mov eax, 3
    syscall
    test eax, eax
    jnz run_remove_error
    mov eax, 57 # fork
    syscall
    test rax, rax
    js run_remove_error
    jz run_child
    mov rdi, rax
    sub rsp, 16
run_wait:
    mov rsi, rsp
    xor edx, edx
    xor r10d, r10d
    mov eax, 61 # wait4
    syscall
    cmp rax, -4
    je run_wait
    test rax, rax
    js run_remove_error
    mov rdi, r13
    mov eax, 87
    syscall
    test eax, eax
    jnz run_failed
    movzx edi, byte ptr [rsp]
    and edi, 127
    jz run_status
    add edi, 128
    jmp terminate
run_status:
    movzx edi, byte ptr [rsp+1]
    jmp terminate
run_child:
    mov rdi, r13
    push 0
    push r13
    mov rsi, rsp
    mov rdx, [r15+0x600500]
    mov rcx, [rdx]
    lea rdx, [rdx+rcx*8+16] # envp follows argv's null terminator
    mov eax, 59 # execve
    syscall
    jmp run_failed
run_close_error:
    mov eax, 3
    syscall
run_remove_error:
    mov rdi, r13
    mov eax, 87
    syscall
run_failed:
    mov qword ptr [r15+0x600408], 2
    lea rdx, [rip+run_error]
    mov r8d, 19
    call write
    jmp exit_error
run_prefix: .ascii "/tmp/parmanu-run-"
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
