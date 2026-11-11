default rel

SYS_WRITE      equ 1
SYS_CLOSE      equ 3
SYS_SOCKET     equ 41
SYS_ACCEPT     equ 43
SYS_BIND       equ 49
SYS_LISTEN     equ 50
SYS_SETSOCKOPT equ 54
SYS_EXIT_GROUP equ 231

STDERR_FILENO  equ 2

AF_INET        equ 2
SOCK_STREAM    equ 1
SOL_SOCKET     equ 1
SO_REUSEADDR   equ 2
SOMAXCONN      equ 4096

PORT           equ 8080

; struct sockaddr_in { u16 sin_family; u16 sin_port; u32 sin_addr; u8 padding[8]; }
struc sockaddr_in
    .sin_family:    resw 1
    .sin_port:      resw 1
    .sin_addr:      resd 1
    .padding:       resb 8
endstruc

section .rodata

listen_addr:
    istruc sockaddr_in
        at sockaddr_in.sin_family, dw AF_INET
        at sockaddr_in.sin_port,   db  PORT >> 8, PORT & 0xFF
        at sockaddr_in.sin_addr,   db 127, 0, 0, 1
        at sockaddr_in.padding,    times 8 db 0
    iend

reuseaddr_on: dd 1

socket_failed_msg:      db "socket failed", 10
SOCKET_FAILED_MSG_LEN   equ $ - socket_failed_msg
setsockopt_failed_msg:  db "setsockopt failed", 10
SETSOCKOPT_FAILED_MSG_LEN equ $ - setsockopt_failed_msg
bind_failed_msg:        db "bind failed", 10
BIND_FAILED_MSG_LEN     equ $ - bind_failed_msg
listen_failed_msg:      db "listen failed", 10
LISTEN_FAILED_MSG_LEN   equ $ - listen_failed_msg

section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = connection socket
_start:
    ; int socket(int domain, int type, int protocol)
    mov eax, SYS_SOCKET
    mov edi, AF_INET
    mov esi, SOCK_STREAM
    xor edx, edx
    syscall
    test rax, rax
    js .socket_failed
    mov rbx, rax

    ; int setsockopt(int sockfd, int level, int optname, const void *optval, socklen_t optlen)
    mov eax, SYS_SETSOCKOPT
    mov edi, ebx
    mov esi, SOL_SOCKET
    mov edx, SO_REUSEADDR
    lea r10, [reuseaddr_on]
    mov r8d, 4
    syscall
    test rax, rax
    js .setsockopt_failed

    ; int bind(int sockfd, const struct sockaddr *addr, socklen_t addrlen)
    mov eax, SYS_BIND
    mov edi, ebx
    lea rsi, [listen_addr]
    mov edx, sockaddr_in_size
    syscall
    test rax, rax
    js .bind_failed

    ; int listen(int sockfd, int backlog)
    mov eax, SYS_LISTEN
    mov edi, ebx
    mov esi, SOMAXCONN
    syscall
    test rax, rax
    js .listen_failed

.accept_loop:
    ; int accept(int sockfd, struct sockaddr *addr, socklen_t *addrlen)
    mov eax, SYS_ACCEPT
    mov edi, ebx
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js .accept_loop
    mov r12, rax

    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    jmp .accept_loop
    
    ; noreturn void _exit(int status)
    mov eax, SYS_EXIT_GROUP
    xor edi, edi
    syscall

.socket_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [socket_failed_msg]
    mov esi, SOCKET_FAILED_MSG_LEN
    call fatal

.setsockopt_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [setsockopt_failed_msg]
    mov esi, SETSOCKOPT_FAILED_MSG_LEN
    call fatal

.bind_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [bind_failed_msg]
    mov esi, BIND_FAILED_MSG_LEN
    call fatal

.listen_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [listen_failed_msg]
    mov esi, LISTEN_FAILED_MSG_LEN
    call fatal

; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
fatal:
    mov r8, rdx

    ; ssize_t write(int fd, const void *buf, size_t count)
    mov rdx, rsi
    mov rsi, rdi
    mov edi, STDERR_FILENO
    mov eax, SYS_WRITE
    syscall

    ; noreturn void exit_group(int status)
    mov edi, r8d
    neg edi
    mov eax, SYS_EXIT_GROUP
    syscall

