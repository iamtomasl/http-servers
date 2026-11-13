default rel

SYS_READ        equ 0
SYS_WRITE       equ 1
SYS_CLOSE       equ 3
SYS_MMAP        equ 9
SYS_MPROTECT    equ 10
SYS_MUNMAP      equ 11
SYS_SOCKET      equ 41
SYS_ACCEPT      equ 43
SYS_SENDTO      equ 44
SYS_BIND        equ 49
SYS_LISTEN      equ 50
SYS_SETSOCKOPT  equ 54
SYS_EXIT        equ 60
SYS_EXIT_GROUP  equ 231
SYS_CLONE3      equ 435

STDERR_FILENO   equ 2

PROT_NONE       equ 0x0
PROT_READ       equ 0x1
PROT_WRITE      equ 0x2
MAP_PRIVATE     equ 0x02
MAP_ANONYMOUS   equ 0x20

CLONE_VM        equ 0x100
CLONE_FS        equ 0x200
CLONE_FILES     equ 0x400
CLONE_SIGHAND   equ 0x800
CLONE_THREAD    equ 0x10000
THREAD_FLAGS    equ CLONE_VM | CLONE_FS | CLONE_FILES | CLONE_SIGHAND | CLONE_THREAD
CLONE_ARGS_SIZE_VER0 equ 64

AF_INET         equ 2
SOCK_STREAM     equ 1
SOL_SOCKET      equ 1
SO_REUSEADDR    equ 2
SOMAXCONN       equ 4096
MSG_NOSIGNAL    equ 0x4000

PORT            equ 8080

REQUEST_BUF_SIZE equ 4096
HEADER_END      equ `\r\n\r\n`

STACK_SIZE      equ 65536
GUARD_SIZE      equ 4096
STACK_MAPPING_SIZE equ GUARD_SIZE + STACK_SIZE

; struct sockaddr_in { u16 sin_family; u16 sin_port; u32 sin_addr; u8 padding[8]; }
struc sockaddr_in
    .sin_family:    resw 1
    .sin_port:      resw 1
    .sin_addr:      resd 1
    .padding:       resb 8
endstruc

; struct clone_args { u64 flags; u64 pidfd; u64 child_tid; u64 parent_tid;
;                     u64 exit_signal; u64 stack; u64 stack_size; u64 tls; }
struc clone_args
    .flags:         resq 1
    .pidfd:         resq 1
    .child_tid:     resq 1
    .parent_tid:    resq 1
    .exit_signal:   resq 1
    .stack:         resq 1
    .stack_size:    resq 1
    .tls:           resq 1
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

section .data

thread_args:
    istruc clone_args
        at clone_args.flags,        dq THREAD_FLAGS
        at clone_args.pidfd,        dq 0
        at clone_args.child_tid,    dq 0
        at clone_args.parent_tid,   dq 0
        at clone_args.exit_signal,  dq 0
        at clone_args.stack,        dq 0
        at clone_args.stack_size,   dq STACK_MAPPING_SIZE
        at clone_args.tls,          dq 0
    iend

    times (clone_args_size - CLONE_ARGS_SIZE_VER0) db 0
    times (CLONE_ARGS_SIZE_VER0 - clone_args_size) db 0
        
section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = connection socket, r13 = thread stack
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

    ; void *mmap(void *addr, size_t length, int prot, int flags, int fd, off_t offset)
    mov eax, SYS_MMAP
    xor edi, edi
    mov esi, STACK_MAPPING_SIZE
    mov edx, PROT_READ | PROT_WRITE
    mov r10d, MAP_PRIVATE | MAP_ANONYMOUS
    mov r8d, -1
    xor r9d, r9d
    syscall
    cmp rax, -4095
    jae .close_connection
    mov r13, rax

    ; int mprotect(void *addr, size_t len, int prot)
    mov eax, SYS_MPROTECT
    mov rdi, r13
    mov esi, GUARD_SIZE
    mov edx, PROT_NONE
    syscall
    test rax, rax
    js .unmap_stack

    ; long clone3(struct clone_args *cl_args, size_t size)
    mov [thread_args + clone_args.stack], r13
    mov eax, SYS_CLONE3
    lea rdi, [thread_args]
    mov esi, CLONE_ARGS_SIZE_VER0
    syscall
    test rax, rax
    jz .thread
    jns .accept_loop

.unmap_stack:
    ; int munmap(void *addr, size_t length)
    mov eax, SYS_MUNMAP
    mov rdi, r13
    mov esi, STACK_SIZE
    syscall

.close_connection:
    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    jmp .accept_loop

.thread:
    ; void handle_connection(i32 fd)
    mov edi, r12d
    call handle_connection

    ; int munmap(void *addr, size_t length)
    mov eax, SYS_MUNMAP
    mov rdi, r13
    mov esi, STACK_SIZE
    syscall

    ; noreturn void exit(int status)
    mov eax, SYS_EXIT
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

; void handle_connection(i32 fd)
;   r12 = connection socket, r13 = bytes received, r14 = bytes sent
handle_connection:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    push r14
    sub rsp, REQUEST_BUF_SIZE + 8

    mov r12d, edi
    xor r13d, r13d

.read_loop:
    ; ssize_t read(int fd, void *buf, size_t count)
    mov eax, SYS_READ
    mov edi, r12d
    lea rsi, [rsp + r13]
    mov edx, REQUEST_BUF_SIZE
    sub rdx, r13
    syscall
    test rax, rax
    jle .close_connection
    add r13, rax

    ; bool has_header_end(const u8 *buf, u64 len)
    mov rdi, rsp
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

    add rsp, REQUEST_BUF_SIZE + 8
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

