default rel

SYS_READ        equ 0
SYS_WRITE       equ 1
SYS_CLOSE       equ 3
SYS_POLL        equ 7
SYS_SOCKET      equ 41
SYS_SENDTO      equ 44
SYS_BIND        equ 49
SYS_LISTEN      equ 50
SYS_SETSOCKOPT  equ 54
SYS_EXIT_GROUP  equ 231
SYS_ACCEPT4     equ 288

STDERR_FILENO   equ 2

AF_INET         equ 2
SOCK_STREAM     equ 1
SOCK_NONBLOCK   equ 0x800
SOL_SOCKET      equ 1
SO_REUSEADDR    equ 2
SOMAXCONN       equ 4096
MSG_NOSIGNAL    equ 0x4000

POLLIN          equ 0x0001
POLLOUT         equ 0x0004

EAGAIN          equ 11
EMFILE          equ 24

PORT            equ 8080

MAX_FDS         equ 1024

REQUEST_BUF_SIZE equ 4096
HEADER_END      equ `\r\n\r\n`

; struct pollfd { i32 fd; i16 events; i16 revents; }
struc pollfd
    .fd:            resd 1
    .events:        resw 1
    .revents:       resw 1
endstruc

; struct conn { u64 received; u64 sent; u8 buf[4096]; }
struc conn
    .received:      resq 1
    .sent:          resq 1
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
poll_failed_msg:        db "poll failed", 10
POLL_FAILED_MSG_LEN     equ $ - poll_failed_msg

section .bss

pollfds:        resb MAX_FDS * pollfd_size
conns:          resb MAX_FDS * conn_size

section .text

global _start

; noreturn void _start(void)
;   rbx = listening socket, r12 = pollfd count, r13 = pollfd index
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

    ; make the listening socket the first pollfd
    mov [pollfds + pollfd.fd], ebx
    mov word [pollfds + pollfd.events], POLLIN
    mov r12d, 1

.poll_loop:
    ; int poll(struct pollfd *fds, nfds_t nfds, int timeout)
    mov eax, SYS_POLL
    lea rdi, [pollfds]
    mov rsi, r12
    mov edx, -1
    syscall
    test rax, rax
    js .poll_failed

    cmp word [pollfds + pollfd.revents], 0
    je .scan_connections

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
    js .scan_connections
    cmp eax, MAX_FDS
    jae .reject_connection

    ; append the connection to the connection and pollfd tables
    imul ecx, eax, conn_size
    lea rdx, [conns]
    mov qword [rdx + rcx + conn.received], 0
    lea rdx, [pollfds]
    mov [rdx + r12 * pollfd_size + pollfd.fd], eax
    mov word [rdx + r12 * pollfd_size + pollfd.events], POLLIN
    mov word [rdx + r12 * pollfd_size + pollfd.revents], 0
    inc r12
    jmp .accept_loop

.reject_connection:
    ; int close(int fd)
    mov edi, eax
    mov eax, SYS_CLOSE
    syscall
    jmp .accept_loop

.disable_listener:
    not dword [pollfds + pollfd.fd]
    jmp .scan_connections

.scan_connections:
    mov r13d, 1

.scan_loop:
    cmp r13, r12
    jae .poll_loop
    lea rdi, [pollfds]
    lea rdi, [rdi + r13 * pollfd_size]
    cmp word [rdi + pollfd.revents], 0
    je .next_entry
    cmp word [rdi + pollfd.events], POLLOUT
    je .writable

    ; bool on_readable(struct pollfd *entry)
    call on_readable
    jmp .handled

.writable:
    ; bool on_writable(struct pollfd *entry)
    call on_writable

.handled:
    test al, al
    jz .next_entry

    ; int close(int fd)
    lea rdx, [pollfds]
    mov eax, SYS_CLOSE
    mov edi, [rdx + r13 * pollfd_size + pollfd.fd]
    syscall

    ; move the last pollfd into the closed connection's slot
    dec r12
    mov rax, [rdx + r12 * pollfd_size]
    mov [rdx + r13 * pollfd_size], rax

    ; re-enable the listener if it was disabled for lack of fds
    cmp dword [pollfds + pollfd.fd], 0
    jge .scan_loop
    not dword [pollfds + pollfd.fd]
    jmp .scan_loop

.next_entry:
    inc r13
    jmp .scan_loop
    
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

.poll_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov rdx, rax
    lea rdi, [poll_failed_msg]
    mov esi, POLL_FAILED_MSG_LEN
    call fatal

; bool on_readable(struct pollfd *entry)
;   rbx = pollfd entry, r12 = connection socket, r13 = connection state
on_readable:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8

    mov rbx, rdi
    mov r12d, [rbx + pollfd.fd]
    imul r13d, r12d, conn_size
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
    je .keep_open
    test rax, rax
    jle .finished
    add [r13 + conn.received], rax

    ; bool has_header_end(const u8 *buf, u64 len)
    lea rdi, [r13 + conn.buf]
    mov rsi, [r13 + conn.received]
    call has_header_end
    test al, al
    jnz .request_complete
    cmp qword [r13 + conn.received], REQUEST_BUF_SIZE
    jb .keep_open
    jmp .finished

.request_complete:
    mov qword [r13 + conn.sent], 0

    ; bool send_response(i32 fd, struct conn *conn)
    mov rsi, r13
    mov edi, r12d
    call send_response
    test al, al
    jnz .finished
    mov word [rbx + pollfd.events], POLLOUT
    jmp .keep_open

.finished:
    mov eax, 1
    jmp .return

.keep_open:
    xor eax, eax

.return:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

; bool on_writable(struct pollfd *entry)
on_writable:
    ; bool send_response(i32 fd, struct conn *conn)
    mov edi, [rdi + pollfd.fd]
    imul esi, edi, conn_size
    lea rax, [conns]
    add rsi, rax
    jmp send_response

; bool send_response(i32 fd, struct conn *conn)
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
    mov eax, 1
    pop rbx
    ret

.would_block:
    xor eax, eax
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

