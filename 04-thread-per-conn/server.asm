default rel

SYS_READ       equ 0
SYS_WRITE      equ 1
SYS_CLOSE      equ 3
SYS_RT_SIGACTION equ 13
SYS_SOCKET     equ 41
SYS_ACCEPT     equ 43
SYS_SENDTO     equ 44
SYS_BIND       equ 49
SYS_LISTEN     equ 50
SYS_SETSOCKOPT equ 54
SYS_FORK       equ 57
SYS_EXIT_GROUP equ 231

STDERR_FILENO  equ 2

SIGCHLD        equ 17
SIG_IGN        equ 1
SIGSET_SIZE    equ 8

AF_INET        equ 2
SOCK_STREAM    equ 1
SOL_SOCKET     equ 1
SO_REUSEADDR   equ 2
SOMAXCONN      equ 4096
MSG_NOSIGNAL   equ 0x4000

PORT           equ 8080

REQUEST_BUF_SIZE equ 4096
HEADER_END     equ `\r\n\r\n`

; struct sockaddr_in { u16 sin_family; u16 sin_port; u32 sin_addr; u8 padding[8]; }
struc sockaddr_in
    .sin_family:    resw 1
    .sin_port:      resw 1
    .sin_addr:      resd 1
    .padding:       resb 8
endstruc

; struct kernel_sigaction { void *handler; u64 flags; void *restorer; u64 mask; }
struc kernel_sigaction
    .handler:       resq 1
    .flags:         resq 1
    .restorer:      resq 1
    .mask:          resq 1
endstruc

section .rodata

ignore_action:
    istruc kernel_sigaction
        at kernel_sigaction.handler,  dq SIG_IGN
        at kernel_sigaction.flags,    dq 0
        at kernel_sigaction.restorer, dq 0
        at kernel_sigaction.mask,     dq 0
    iend
        

listen_addr:
    istruc sockaddr_in
        at sockaddr_in.sin_family, dw AF_INET
        at sockaddr_in.sin_port,   db  PORT >> 8, PORT & 0xFF
        at sockaddr_in.sin_addr,   db 127, 0, 0, 1
        at sockaddr_in.padding,    times 8 db 0
    iend

reuseaddr_on: dd 1

response:
    db `HTTP/1.1 200 OK\r\n`
    db `Content-Type: text/plain\r\n`
    db `Content-Length: `, '0' + RESPONSE_BODY_LEN / 10, '0' + RESPONSE_BODY_LEN % 10, `\r\n`
    db `Connection: close\r\n`
    db `\r\n`
response_body:
    db `Hello, world!\n`
response_end:

RESPONSE_LEN        equ response_end - response
RESPONSE_BODY_LEN   equ response_end - response_body

    times -(RESPONSE_BODY_LEN < 10) db 0
    times -(RESPONSE_BODY_LEN > 99) db 0

rt_sigaction_failed_msg: db "rt_sigaction failed", 10
RT_SIGACTION_FAILED_MSG_LEN equ $ - rt_sigaction_failed_msg
socket_failed_msg:      db "socket failed", 10
SOCKET_FAILED_MSG_LEN   equ $ - socket_failed_msg
setsockopt_failed_msg:  db "setsockopt failed", 10
SETSOCKOPT_FAILED_MSG_LEN equ $ - setsockopt_failed_msg
bind_failed_msg:        db "bind failed", 10
BIND_FAILED_MSG_LEN     equ $ - bind_failed_msg
listen_failed_msg:      db "listen failed", 10
LISTEN_FAILED_MSG_LEN   equ $ - listen_failed_msg

section .bss

request_buf: resb REQUEST_BUF_SIZE

section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = connection socket
_start:
    ; int rt_sigaction(int signum, const struct sigaction *act, struct sigaction *oldact, size_t sigsetsize)
    mov eax, SYS_RT_SIGACTION
    mov edi, SIGCHLD
    lea rsi, [ignore_action]
    xor edx, edx
    mov r10d, SIGSET_SIZE
    syscall
    test rax, rax
    js .rt_sigaction_failed
    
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

    ; pid_t fork(void)
    mov eax, SYS_FORK
    syscall
    test rax, rax
    jz .child

    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    jmp .accept_loop

.child:
    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, ebx
    syscall

    ; void handle_connection(i32 fd)
    mov edi, r12d
    call handle_connection

    ; noreturn void exit_group(int status)
    mov eax, SYS_EXIT_GROUP
    xor edi, edi
    syscall

.rt_sigaction_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [rt_sigaction_failed_msg]
    mov esi, RT_SIGACTION_FAILED_MSG_LEN
    call fatal
    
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

; void handle_connection(i32 fd)
;   r12 = connection socket, r13 = bytes received, r14 = bytes sent
handle_connection:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    push r14
    sub rsp, 8

    mov r12d, edi
    xor r13d, r13d

.read_loop:
    ; ssize_t read(int fd, void *buf, size_t count)
    mov eax, SYS_READ
    mov edi, r12d
    lea rsi, [request_buf]
    add rsi, r13
    mov edx, REQUEST_BUF_SIZE
    sub rdx, r13
    syscall
    test rax, rax
    jle .close_connection
    add r13, rax

    ; bool has_header_end(const u8 *buf, u64 len)
    lea rdi, [request_buf]
    mov rsi, r13
    call has_header_end
    test al, al
    jnz .request_complete
    cmp r13, REQUEST_BUF_SIZE
    jb .read_loop
    jmp .close_connection

.request_complete:
    xor r14d, r14d

.send_loop:
    ; ssize_t sendto(int sockfd, const void *buf, size_t len, int flags, const struct sockaddr *dest_addr, socklen_t addrlen)
    mov eax, SYS_SENDTO
    mov edi, r12d
    lea rsi, [response]
    add rsi, r14
    mov edx, RESPONSE_LEN
    sub rdx, r14
    mov r10d, MSG_NOSIGNAL
    xor r8d, r8d
    xor r9d, r9d
    syscall
    test rax, rax
    jle .close_connection
    add r14, rax
    cmp r14, RESPONSE_LEN
    jb .send_loop
    
.close_connection:
    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall

    add rsp, 8
    pop r14
    pop r13
    pop r12
    pop rbp
    ret

; bool has_header_end(const u8 *buf, u64 len)
has_header_end:
    xor eax, eax
    cmp rsi, 4
    jb .done
    lea rdx, [rdi + rsi - 3]

.loop:
    cmp dword [rdi], HEADER_END
    je .found
    inc rdi
    cmp rdi, rdx
    jb .loop
    ret

.found:
    mov eax, 1

.done:
    ret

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

