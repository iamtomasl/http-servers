default rel

SYS_READ        equ 0
SYS_WRITE       equ 1
SYS_CLOSE       equ 3
SYS_SOCKET      equ 41
SYS_SENDTO      equ 44
SYS_BIND        equ 49
SYS_LISTEN      equ 50
SYS_SETSOCKOPT  equ 54
SYS_EXIT_GROUP  equ 231
SYS_EPOLL_WAIT  equ 232
SYS_EPOLL_CTL   equ 233
SYS_ACCEPT4     equ 288
SYS_EPOLL_CREATE1 equ 291

STDERR_FILENO   equ 2

AF_INET         equ 2
SOCK_STREAM     equ 1
SOCK_NONBLOCK   equ 0x800
SOL_SOCKET      equ 1
SO_REUSEADDR    equ 2
SOMAXCONN       equ 4096
MSG_NOSIGNAL    equ 0x4000

EPOLL_CTL_ADD   equ 1
EPOLL_CTL_DEL   equ 2
EPOLL_CTL_MOD   equ 3
EPOLLIN         equ 0x0001
EPOLLOUT        equ 0x0004

EAGAIN          equ 11
EMFILE          equ 24

PORT            equ 8080

MAX_FDS         equ 1024
MAX_EVENTS      equ 64

REQUEST_BUF_SIZE equ 4096
HEADER_END      equ `\r\n\r\n`

; struct epoll_event { u32 events; u64 data; } (packed on x86-64)
struc epoll_event
    .events:        resd 1
    .data:          resq 1
endstruc

; struct conn { u64 received; u64 sent; u32 events; u32 padding; u8 buf[4096]; }
struc conn
    .received:      resq 1
    .sent:          resq 1
    .events:        resd 1
    .padding:       resd 1
    .buf:           resb REQUEST_BUF_SIZE
endstruc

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
        at sockaddr_in.sin_family,  dw AF_INET
        at sockaddr_in.sin_port,    db PORT >> 8, PORT & 0xFF
        at sockaddr_in.sin_addr,    db 127, 0, 0, 1
        at sockaddr_in.padding,     times 8 db 0
    iend

reuseaddr_on:   dd 1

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
epoll_create1_failed_msg: db "epoll_create1 failed", 10
EPOLL_CREATE1_FAILED_MSG_LEN equ $ - epoll_create1_failed_msg
epoll_ctl_failed_msg:   db "epoll_ctl failed", 10
EPOLL_CTL_FAILED_MSG_LEN equ $ - epoll_ctl_failed_msg
epoll_wait_failed_msg:  db "epoll_wait failed", 10
EPOLL_WAIT_FAILED_MSG_LEN equ $ - epoll_wait_failed_msg

section .bss

conns:          resb MAX_FDS * conn_size
ready_events:   resb MAX_EVENTS * epoll_event_size
new_event:      resb epoll_event_size
listener_disabled: resb 1

section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = epoll instance, r13 = ready event count
;   r14 = ready event index, r15 = current fd
_start:
    ; int socket(int domain, int type, int protocol)
    mov eax, SYS_SOCKET
    mov edi, AF_INET
    mov esi, SOCK_STREAM | SOCK_NONBLOCK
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

    ; int epoll_create1(int flags)
    mov eax, SYS_EPOLL_CREATE1
    xor edi, edi
    syscall
    test rax, rax
    js .epoll_create1_failed
    mov r12, rax

    ; int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event)
    mov dword [new_event + epoll_event.events], EPOLLIN
    mov [new_event + epoll_event.data], rbx
    mov eax, SYS_EPOLL_CTL
    mov edi, r12d
    mov esi, EPOLL_CTL_ADD
    mov edx, ebx
    lea r10, [new_event]
    syscall
    test rax, rax
    js .epoll_ctl_failed

.wait_loop:
    ; int epoll_wait(int epfd, struct epoll_event *events, int maxevents, int timeout)
    mov eax, SYS_EPOLL_WAIT
    mov edi, r12d
    lea rsi, [ready_events]
    mov edx, MAX_EVENTS
    mov r10d, -1
    syscall
    test rax, rax
    js .epoll_wait_failed
    mov r13, rax
    xor r14d, r14d

.event_loop:
    cmp r14, r13
    jae .wait_loop
    imul eax, r14d, epoll_event_size
    lea rdx, [ready_events]
    mov r15, [rdx + rax + epoll_event.data]
    inc r14
    cmp r15, rbx
    je .accept_loop

    ; dispatch on what the connection is waiting for
    imul eax, r15d, conn_size
    lea rdx, [conns]
    cmp dword [rdx + rax + conn.events], EPOLLOUT
    je .writable

    ; u32 on_readable(i32 fd)
    mov edi, r15d
    call on_readable
    jmp .handled

.writable:
    ; u32 on_writable(i32 fd)
    mov edi, r15d
    call on_writable

.handled:
    test eax, eax
    jz .close_connection
    imul ecx, r15d, conn_size
    lea rdx, [conns]
    cmp [rdx + rcx + conn.events], eax
    je .event_loop
    mov [rdx + rcx + conn.events], eax

    ; int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event)
    mov [new_event + epoll_event.events], eax
    mov [new_event + epoll_event.data], r15
    mov eax, SYS_EPOLL_CTL
    mov edi, r12d
    mov esi, EPOLL_CTL_MOD
    mov edx, r15d
    lea r10, [new_event]
    syscall
    test rax, rax
    jns .event_loop

.close_connection:
    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r15d
    syscall

    ; re-enable the listener if it was disabled for lack of fds
    cmp byte [listener_disabled], 0
    je .event_loop
    mov byte [listener_disabled], 0

    ; int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event)
    mov dword [new_event + epoll_event.events], EPOLLIN
    mov [new_event + epoll_event.data], rbx
    mov eax, SYS_EPOLL_CTL
    mov edi, r12d
    mov esi, EPOLL_CTL_ADD
    mov edx, ebx
    lea r10, [new_event]
    syscall
    test rax, rax
    js .epoll_ctl_failed
    jmp .event_loop

.accept_loop:
    ; int accept4(int sockfd, struct sockaddr *addr, socklen_t *addrlen, int flags)
    mov eax, SYS_ACCEPT4
    mov edi, ebx
    xor esi, esi
    xor edx, edx
    mov r10d, SOCK_NONBLOCK
    syscall
    cmp rax, -EMFILE
    je .disable_listener
    test rax, rax
    js .event_loop
    mov r15, rax
    cmp r15d, MAX_FDS
    jae .drop_connection

    ; start the connection in the reading state
    imul ecx, r15d, conn_size
    lea rdx, [conns]
    mov qword [rdx + rcx + conn.received], 0
    mov qword [rdx + rcx + conn.events], EPOLLIN

    ; int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event)
    mov dword [new_event + epoll_event.events], EPOLLIN
    mov [new_event + epoll_event.data], r15
    mov eax, SYS_EPOLL_CTL
    mov edi, r12d
    mov esi, EPOLL_CTL_ADD
    mov edx, r15d
    lea r10, [new_event]
    syscall
    test rax, rax
    jns .accept_loop

.drop_connection:
    ; int close(int fd)
    mov eax, SYS_CLOSE
    mov edi, r15d
    syscall
    jmp .accept_loop

.disable_listener:
    cmp byte [listener_disabled], 0
    jne .event_loop
    mov byte [listener_disabled], 1

    ; int epoll_ctl(int epfd, int op, int fd, struct epoll_event *event)
    mov eax, SYS_EPOLL_CTL
    mov edi, r12d
    mov esi, EPOLL_CTL_DEL
    mov edx, ebx
    xor r10d, r10d
    syscall
    test rax, rax
    js .epoll_ctl_failed
    jmp .event_loop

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

.epoll_create1_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [epoll_create1_failed_msg]
    mov esi, EPOLL_CREATE1_FAILED_MSG_LEN
    call fatal

.epoll_ctl_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [epoll_ctl_failed_msg]
    mov esi, EPOLL_CTL_FAILED_MSG_LEN
    call fatal

.epoll_wait_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [epoll_wait_failed_msg]
    mov esi, EPOLL_WAIT_FAILED_MSG_LEN
    call fatal

; u32 on_readable(i32 fd)
;   r12 = connection socket, r13 = connection state
on_readable:
    push rbp
    mov rbp, rsp
    push r12
    push r13

    mov r12d, edi
    imul r13d, edi, conn_size
    lea rax, [conns]
    add r13, rax

    ; ssize_t read(int fd, void *buf, size_t count)
    mov eax, SYS_READ
    mov edi, r12d
    lea rsi, [r13 + conn.buf]
    add rsi, [r13 + conn.received]
    mov edx, REQUEST_BUF_SIZE
    sub rdx, [r13 + conn.received]
    syscall
    cmp rax, -EAGAIN
    je .keep_reading
    test rax, rax
    jle .close
    add [r13 + conn.received], rax

    ; bool has_header_end(const u8 *buf, u64 len)
    lea rdi, [r13 + conn.buf]
    mov rsi, [r13 + conn.received]
    call has_header_end
    test al, al
    jnz .request_complete
    cmp qword [r13 + conn.received], REQUEST_BUF_SIZE
    jb .keep_reading

.close:
    xor eax, eax
    jmp .return

.request_complete:
    mov qword [r13 + conn.sent], 0

    ; u32 send_response(i32 fd, struct conn *conn)
    mov rsi, r13
    mov edi, r12d
    call send_response
    jmp .return

.keep_reading:
    mov eax, EPOLLIN

.return:
    pop r13
    pop r12
    pop rbp
    ret

; u32 on_writable(i32 fd)
on_writable:
    ; u32 send_response(i32 fd, struct conn *conn)
    imul esi, edi, conn_size
    lea rax, [conns]
    add rsi, rax
    jmp send_response

; u32 send_response(i32 fd, struct conn *conn)
;   rbx = connection state
send_response:
    push rbx
    mov rbx, rsi

.send_loop:
    ; ssize_t sendto(int sockfd, const void *buf, size_t len, int flags, const struct sockaddr *dest_addr, socklen_t addrlen)
    mov eax, SYS_SENDTO
    lea rsi, [response]
    add rsi, [rbx + conn.sent]
    mov edx, RESPONSE_LEN
    sub rdx, [rbx + conn.sent]
    mov r10d, MSG_NOSIGNAL
    xor r8d, r8d
    xor r9d, r9d
    syscall
    cmp eax, -EAGAIN
    je .would_block
    test rax, rax
    jle .done
    add [rbx + conn.sent], rax
    cmp qword [rbx + conn.sent], RESPONSE_LEN
    jb .send_loop

.done:
    xor eax, eax
    pop rbx
    ret

.would_block:
    mov eax, EPOLLOUT
    pop rbx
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

