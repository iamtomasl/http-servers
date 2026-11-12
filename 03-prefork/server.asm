default rel

SYS_READ        equ 0
SYS_WRITE       equ 1
SYS_CLOSE       equ 3
SYS_GETPID      equ 39
SYS_SOCKET      equ 41
SYS_ACCEPT      equ 43
SYS_SENDTO      equ 44
SYS_BIND        equ 49
SYS_LISTEN      equ 50
SYS_SETSOCKOPT  equ 54
SYS_FORK        equ 57
SYS_WAIT4       equ 61
SYS_GETPPID     equ 110
SYS_PRCTL       equ 157
SYS_EXIT_GROUP  equ 231

STDERR_FILENO   equ 2

SIGTERM         equ 15
PR_SET_PDEATHSIG equ 1

AF_INET         equ 2
SOCK_STREAM     equ 1
SOL_SOCKET      equ 1
SO_REUSEADDR    equ 2
SOMAXCONN       equ 4096
MSG_NOSIGNAL    equ 0x4000

PORT            equ 8080

WORKER_COUNT    equ 16

REQUEST_BUF_SIZE equ 4096
HEADER_END      equ `\r\n\r\n`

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

socket_failed_msg:      db "socket failed", 10
SOCKET_FAILED_MSG_LEN   equ $ - socket_failed_msg
setsockopt_failed_msg:  db "setsockopt failed", 10
SETSOCKOPT_FAILED_MSG_LEN equ $ - setsockopt_failed_msg
bind_failed_msg:        db "bind failed", 10
BIND_FAILED_MSG_LEN     equ $ - bind_failed_msg
listen_failed_msg:      db "listen failed", 10
LISTEN_FAILED_MSG_LEN   equ $ - listen_failed_msg
fork_failed_msg:        db "fork failed", 10
FORK_FAILED_MSG_LEN     equ $ - fork_failed_msg
wait4_failed_msg:       db "wait4 failed", 10
WAIT4_FAILED_MSG_LEN    equ $ - wait4_failed_msg
prctl_failed_msg:       db "prctl failed", 10
PRCTL_FAILED_MSG_LEN    equ $ - prctl_failed_msg

section .bss

request_buf: resb REQUEST_BUF_SIZE

section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = workers left to spawn, r13 = own pid
_start:
    ; pid_t getpid(void)
    mov eax, SYS_GETPID
    syscall
    mov r13, rax
    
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

    mov r12d, WORKER_COUNT

.spawn_loop:
    ; pid_t fork(void)
    mov eax, SYS_FORK
    syscall
    test rax, rax
    js .fork_failed
    jz .child
    dec r12d
    jnz .spawn_loop

.wait_loop:
    ; pid_t wait4(pid_t pid, int *wstatus, int options, struct rusage *rusage)
    mov eax, SYS_WAIT4
    mov edi, -1
    xor esi, esi
    xor edx, edx
    xor r10d, r10d
    syscall
    test rax, rax
    js .wait4_failed

    ; pid_t fork(void)
    mov eax, SYS_FORK
    syscall
    test rax, rax
    jz .child
    jmp .wait_loop

.child:
    ; noreturn void worker(i32 listen_fd, i32 parent_pid)
    mov esi, r13d
    mov edi, ebx
    call worker
    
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

.fork_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [fork_failed_msg]
    mov esi, FORK_FAILED_MSG_LEN
    call fatal

.wait4_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [wait4_failed_msg]
    mov esi, WAIT4_FAILED_MSG_LEN
    call fatal

; noreturn void worker(i32 listen_fd, i32 parent_pid)
;   rbx = listening socket, r12 = parent pid
worker:
    push rbp
    mov rbp, rsp
    mov ebx, edi
    mov r12d, esi

    ; int prctl(int option, unsigned long arg2, unsigned long arg3, unsigned long arg4, unsigned long arg5)
    mov eax, SYS_PRCTL
    mov edi, PR_SET_PDEATHSIG
    mov esi, SIGTERM
    xor edx, edx
    xor r10d, r10d
    xor r8d, r8d
    syscall
    test rax, rax
    js .prctl_failed

    ; pid_t getppid(void)
    mov eax, SYS_GETPPID
    syscall
    cmp eax, r12d
    jne .parent_gone
    
.accept_loop:
    ; int accept(int sockfd, struct sockaddr *addr, socklen_t *addrlen)
    mov eax, SYS_ACCEPT
    mov edi, ebx
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js .accept_loop

    ; void handle_connection(i32 fd)
    mov edi, eax
    call handle_connection
    jmp .accept_loop

.parent_gone:
    ; noreturn void exit_group(int status)
    mov eax, SYS_EXIT_GROUP
    xor edi, edi
    syscall

.prctl_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [prctl_failed_msg]
    mov esi, PRCTL_FAILED_MSG_LEN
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

