default rel

SYS_EXIT equ 60

section .text

global _start

; noreturn void _start(void)
_start:
    ; noreturn void _exit(int status)
    mov eax, SYS_EXIT
    xor edi, edi
    syscall

