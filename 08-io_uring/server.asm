default rel

SYS_READ        equ 0
SYS_WRITE       equ 1
SYS_CLOSE       equ 3
SYS_MMAP        equ 9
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
SYS_IO_URING_SETUP equ 425
SYS_IO_URING_ENTER equ 426
SYS_IO_URING_REGISTER equ 427

STDERR_FILENO   equ 2

PROT_READ       equ 0x1
PROT_WRITE      equ 0x2
MAP_SHARED      equ 0x01
MAP_POPULATE    equ 0x8000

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

IORING_OFF_SQ_RING equ 0
IORING_OFF_CQ_RING equ 0x8000000
IORING_OFF_SQES equ 0x10000000
IORING_ENTER_GETEVENTS equ 1
IORING_OP_NOP   equ 0
IORING_OP_ACCEPT equ 13
IORING_OP_CLOSE equ 19
IORING_OP_SEND  equ 26
IORING_OP_RECV  equ 27
IORING_REGISTER_PROBE equ 8
IO_URING_OP_SUPPORTED equ 1

EAGAIN          equ 11
EMFILE          equ 24
EOPNOTSUPP      equ 95

PORT            equ 8080

MAX_FDS         equ 1024
MAX_EVENTS      equ 64
SQ_ENTRIES      equ 2048
NOP_MARKER      equ 'NOP'
PROBE_OPS       equ 64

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

; struct io_sqring_offsets { u32 head; u32 tail; u32 ring_mask; u32 ring_entries;
;                            u32 flags; u32 dropped; u32 array; u32 resv1; u64 user_addr; }
struc io_sqring_offsets
    .head:          resd 1
    .tail:          resd 1
    .ring_mask:     resd 1
    .ring_entries:  resd 1
    .flags:         resd 1
    .dropped:       resd 1
    .array:         resd 1
    .resv1:         resd 1
    .user_addr:     resq 1
endstruc

; struct io_cqring_offsets { u32 head; u32 tail; u32 ring_mask; u32 ring_entries;
;                            u32 overflow; u32 cqes; u32 flags; u32 resv1; u64 user_addr; }
struc io_cqring_offsets
    .head:          resd 1
    .tail:          resd 1
    .ring_mask:     resd 1
    .ring_entries:  resd 1
    .overflow:      resd 1
    .cqes:          resd 1
    .flags:         resd 1
    .resv1:         resd 1
    .user_addr:     resq 1
endstruc

; struct io_uring_params { u32 sq_entries; u32 cq_entries; u32 flags; u32 sq_thread_cpu;
;                          u32 sq_thread_idle; u32 features; u32 wq_fd; u32 resv[3];
;                          struct io_sqring_offsets sq_off; struct io_cqring_offsets cq_off; }
struc io_uring_params
    .sq_entries:    resd 1
    .cq_entries:    resd 1
    .flags:         resd 1
    .sq_thread_cpu: resd 1
    .sq_thread_idle: resd 1
    .features:      resd 1
    .wq_fd:         resd 1
    .resv:          resd 3
    .sq_off:        resb io_sqring_offsets_size
    .cq_off:        resb io_cqring_offsets_size
endstruc

; struct io_uring_sqe { u8 opcode; u8 flags; u16 ioprio; i32 fd; u64 off; u64 addr;
;                       u32 len; u32 op_flags; u64 user_data; u8 padding[24]; }
struc io_uring_sqe
    .opcode:        resb 1
    .flags:         resb 1
    .ioprio:        resw 1
    .fd:            resd 1
    .off:           resq 1
    .addr:          resq 1
    .len:           resd 1
    .op_flags:      resd 1
    .user_data:     resq 1
    .padding:       resb 24
endstruc

; struct io_uring_cqe { u64 user_data; i32 res; u32 flags; }
struc io_uring_cqe
    .user_data:     resq 1
    .res:           resd 1
    .flags:         resd 1
endstruc

; struct io_uring_probe_op { u8 op; u8 resv; u16 flags; u32 resv2; }
struc io_uring_probe_op
    .op:            resb 1
    .resv:          resb 1
    .flags:         resw 1
    .resv2:         resd 1
endstruc

; struct io_uring_probe { u8 last_op; u8 ops_len; u16 resv; u32 resv2[3];
;                         struct io_uring_probe_op ops[]; }
struc io_uring_probe
    .last_op:       resb 1
    .ops_len:       resb 1
    .resv:          resw 1
    .resv2:         resd 3
    .ops:
endstruc

; struct uring { u32 *sq_head; u32 *sq_tail; u32 *cq_head; u32 *cq_tail;
;                struct io_uring_sqe *sqes; struct io_uring_cqe *cqes;
;                i32 fd; u32 sq_mask; u32 cq_mask; u32 padding; }
struc uring
    .sq_head:       resq 1
    .sq_tail:       resq 1
    .cq_head:       resq 1
    .cq_tail:       resq 1
    .sqes:          resq 1
    .cqes:          resq 1
    .fd:            resd 1
    .sq_mask:       resd 1
    .cq_mask:       resd 1
    .padding:       resd 1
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
io_uring_setup_failed_msg: db "io_uring_setup failed", 10
IO_URING_SETUP_FAILED_MSG_LEN equ $ - io_uring_setup_failed_msg
sq_ring_mmap_failed_msg: db "SQ ring mmap failed", 10
SQ_RING_MMAP_FAILED_MSG_LEN equ $ - sq_ring_mmap_failed_msg
cq_ring_mmap_failed_msg: db "CQ ring mmap failed", 10
CQ_RING_MMAP_FAILED_MSG_LEN equ $ - cq_ring_mmap_failed_msg
sqes_mmap_failed_msg:   db "SQE array mmap failed", 10
SQES_MMAP_FAILED_MSG_LEN equ $ - sqes_mmap_failed_msg
io_uring_enter_failed_msg: db "io_uring_enter failed", 10
IO_URING_ENTER_FAILED_MSG_LEN equ $ - io_uring_enter_failed_msg
nop_test_failed_msg:    db "io_uring NOP self-test failed", 10
NOP_TEST_FAILED_MSG_LEN equ $ - nop_test_failed_msg
io_uring_register_failed_msg: db "io_uring_register failed", 10
IO_URING_REGISTER_FAILED_MSG_LEN equ $ - io_uring_register_failed_msg
missing_op_msg:         db "io_uring lacks a required operation", 10
MISSING_OP_MSG_LEN      equ $ - missing_op_msg

required_ops:
    db IORING_OP_ACCEPT, IORING_OP_RECV, IORING_OP_SEND, IORING_OP_CLOSE
required_ops_end:

    times io_uring_params_size - 120 db 0
    times 120 - io_uring_params_size db 0
    times io_uring_sqe_size - 64 db 0
    times 64 - io_uring_sqe_size db 0
    times io_uring_cqe_size - 16 db 0
    times 16 - io_uring_cqe_size db 0
    times io_uring_probe_size - 16 db 0
    times 16 - io_uring_probe_size db 0
    times io_uring_probe_op_size - 8 db 0
    times 8 - io_uring_probe_op_size db 0
    times -(SQ_ENTRIES < MAX_FDS + 1) db 0

section .bss

ring_params:    resb io_uring_params_size
ring:           resb uring_size
probe:          resb io_uring_probe_size + PROBE_OPS * io_uring_probe_op_size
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

    ; void ring_init(void)
    call ring_init

    ; void ring_probe(void)
    call ring_probe

    ; void ring_nop_test(void)
    call ring_nop_test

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

; void ring_init(void)
;   rbx = SQ ring mapping, r12 = CQ ring mapping
ring_init:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    ; int io_uring_setup(u32 entries, struct io_uring_params *p)
    mov eax, SYS_IO_URING_SETUP
    mov edi, SQ_ENTRIES
    lea rsi, [ring_params]
    syscall
    test rax, rax
    js .setup_failed
    mov [ring + uring.fd], eax

    ; void *mmap(void *addr, size_t length, int prot, int flags, int fd, off_t offset)
    mov esi, [ring_params + io_uring_params.sq_off + io_sqring_offsets.array]
    mov eax, [ring_params + io_uring_params.sq_entries]
    lea rsi, [rsi + rax * 4]
    mov eax, SYS_MMAP
    xor edi, edi
    mov edx, PROT_READ | PROT_WRITE
    mov r10d, MAP_SHARED | MAP_POPULATE
    mov r8d, [ring + uring.fd]
    mov r9d, IORING_OFF_SQ_RING
    syscall
    cmp rax, -4095
    jae .sq_ring_mmap_failed
    mov rbx, rax
    
    ; void *mmap(void *addr, size_t length, int prot, int flags, int fd, off_t offset)
    mov esi, [ring_params + io_uring_params.cq_off + io_cqring_offsets.cqes]
    mov eax, [ring_params + io_uring_params.cq_entries]
    imul eax, eax, io_uring_cqe_size
    add rsi, rax
    mov eax, SYS_MMAP
    xor edi, edi
    mov edx, PROT_READ | PROT_WRITE
    mov r10d, MAP_SHARED | MAP_POPULATE
    mov r8d, [ring + uring.fd]
    mov r9d, IORING_OFF_CQ_RING
    syscall
    cmp rax, -4095
    jae .cq_ring_mmap_failed
    mov r12, rax
    
    ; void *mmap(void *addr, size_t length, int prot, int flags, int fd, off_t offset)
    mov esi, [ring_params + io_uring_params.sq_entries]
    imul esi, esi, io_uring_sqe_size
    mov eax, SYS_MMAP
    xor edi, edi
    mov edx, PROT_READ | PROT_WRITE
    mov r10d, MAP_SHARED | MAP_POPULATE
    mov r8d, [ring + uring.fd]
    mov r9d, IORING_OFF_SQES
    syscall
    cmp rax, -4095
    jae .sqes_mmap_failed
    mov [ring + uring.sqes], rax

    ; locate the SQ ring's fields
    mov eax, [ring_params + io_uring_params.sq_off + io_sqring_offsets.head]
    add rax, rbx
    mov [ring + uring.sq_head], rax
    mov eax, [ring_params + io_uring_params.sq_off + io_sqring_offsets.tail]
    add rax, rbx
    mov [ring + uring.sq_tail], rax
    mov eax, [ring_params + io_uring_params.sq_off + io_sqring_offsets.ring_mask]
    mov eax, [rbx + rax]
    mov [ring + uring.sq_mask], eax

    ; locate the CQ ring's fields
    mov eax, [ring_params + io_uring_params.cq_off + io_cqring_offsets.head]
    add rax, r12
    mov [ring + uring.cq_head], rax
    mov eax, [ring_params + io_uring_params.cq_off + io_cqring_offsets.tail]
    add rax, r12
    mov [ring + uring.cq_tail], rax
    mov eax, [ring_params + io_uring_params.cq_off + io_cqring_offsets.cqes]
    add rax, r12
    mov [ring + uring.cqes], rax
    mov eax, [ring_params + io_uring_params.cq_off + io_cqring_offsets.ring_mask]
    mov eax, [r12 + rax]
    mov [ring + uring.cq_mask], eax

    ; fill the SQ index array with the identity mapping
    mov edi, [ring_params + io_uring_params.sq_off + io_sqring_offsets.array]
    add rdi, rbx
    mov ecx, [ring_params + io_uring_params.sq_entries]
    lea rdx, [rdi + rcx * 4]
    xor eax, eax

.fill_loop:
    mov [rdi], eax
    inc eax
    add rdi, 4
    cmp rdi, rdx
    jb .fill_loop

    pop r12
    pop rbx
    pop rbp
    ret

.setup_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [io_uring_setup_failed_msg]
    mov     esi, IO_URING_SETUP_FAILED_MSG_LEN
    call    fatal

.sq_ring_mmap_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [sq_ring_mmap_failed_msg]
    mov     esi, SQ_RING_MMAP_FAILED_MSG_LEN
    call    fatal

.cq_ring_mmap_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [cq_ring_mmap_failed_msg]
    mov     esi, CQ_RING_MMAP_FAILED_MSG_LEN
    call    fatal

.sqes_mmap_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [sqes_mmap_failed_msg]
    mov     esi, SQES_MMAP_FAILED_MSG_LEN
    call    fatal

; void ring_probe(void)
ring_probe:
    push rbp
    mov rbp, rsp

    ; int io_uring_register(unsigned fd, unsigned opcode, void *arg, unsigned nr_args)
    mov eax, SYS_IO_URING_REGISTER
    mov edi, [ring + uring.fd]
    mov esi, IORING_REGISTER_PROBE
    lea rdx, [probe]
    mov r10d, PROBE_OPS
    syscall
    test rax, rax
    js .register_failed

    ; check every required opcode against the kernel's answer
    lea rsi, [required_ops]
    lea rdi, [required_ops_end]
    movzx ecx, byte [probe + io_uring_probe.ops_len]
    lea rdx, [probe + io_uring_probe.ops]

.check_loop:
    movzx eax, byte [rsi]
    cmp eax, ecx
    jae .missing_op
    test word [rdx + rax * io_uring_probe_op_size + io_uring_probe_op.flags], IO_URING_OP_SUPPORTED
    jz .missing_op
    inc rsi
    cmp rsi, rdi
    jb .check_loop

    pop rbp
    ret

.register_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [io_uring_register_failed_msg]
    mov     esi, IO_URING_REGISTER_FAILED_MSG_LEN
    call    fatal

.missing_op:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, -EOPNOTSUPP
    lea     rdi, [missing_op_msg]
    mov     esi, MISSING_OP_MSG_LEN
    call    fatal

; void submit(u8 opcode, i32 fd, u64 addr, u32 len, u32 op_flags)
submit:
    mov r9, [ring + uring.sq_tail]
    mov r10d, [r9]
    mov eax, [ring + uring.sq_mask]
    and eax, r10d
    imul eax, eax, io_uring_sqe_size
    add rax, [ring + uring.sqes]

    ; clear the entry so no field from an earlier request survives
    pxor xmm0, xmm0
    movups [rax], xmm0
    movups [rax + 16], xmm0
    movups [rax + 32], xmm0
    movups [rax + 48], xmm0

    mov [rax + io_uring_sqe.opcode], dil
    mov [rax + io_uring_sqe.fd], esi
    mov [rax + io_uring_sqe.addr], rdx
    mov [rax + io_uring_sqe.len], ecx
    mov [rax + io_uring_sqe.op_flags], r8d

    ; user_data = (opcode << 32) | fd
    movzx edi, dil
    shl rdi, 32
    mov esi, esi
    or rdi, rsi
    mov [rax + io_uring_sqe.user_data], rdi

    ; publish the entry
    inc r10d
    mov [r9], r10d
    ret

; i64 ring_enter(u32 min_complete)
ring_enter:
    ; count the entries published since the kernel last consumed the SQ
    mov rcx, [ring + uring.sq_tail]
    mov esi, [rcx]
    mov rcx, [ring + uring.sq_head]
    sub esi, [rcx]

    ; int io_uring_enter(unsigned fd, unsigned to_submit, unsigned min_complete, unsigned flags, const void *arg, size_t argsz)
    mov edx, edi
    mov edi, [ring + uring.fd]
    mov eax, SYS_IO_URING_ENTER
    mov r10d, IORING_ENTER_GETEVENTS
    xor r8d, r8d
    xor r9d, r9d
    syscall
    ret

; void ring_nop_test(void)
ring_nop_test:
    push rbp
    mov rbp, rsp

    ; void submit(u8 opcode, i32 fd, u64 addr, u32 len, u32 op_flags)
    mov edi, IORING_OP_NOP
    mov esi, NOP_MARKER
    xor edx, edx
    xor ecx, ecx
    xor r8d, r8d
    call submit

    ; i64 ring_enter(u32 min_complete)
    mov edi, 1
    call ring_enter
    test rax, rax
    js .enter_failed

    ; take the NOP's completion off the CQ ring
    mov rcx, [ring + uring.cq_head]
    mov edx, [rcx]
    mov rsi, [ring + uring.cq_tail]
    cmp edx, [rsi]
    je .test_failed
    mov eax, [ring + uring.cq_mask]
    and eax, edx
    imul eax, eax, io_uring_cqe_size
    add rax, [ring + uring.cqes]
    cmp dword [rax + io_uring_cqe.res], 0
    jne .test_failed
    inc edx
    mov [rcx], edx

    pop rbp
    ret

.enter_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, rax
    lea     rdi, [io_uring_enter_failed_msg]
    mov     esi, IO_URING_ENTER_FAILED_MSG_LEN
    call    fatal

.test_failed:
    ; noreturn void fatal(const char *msg, u64 len, i64 neg_errno)
    mov     rdx, -1
    lea     rdi, [nop_test_failed_msg]
    mov     esi, NOP_TEST_FAILED_MSG_LEN
    call    fatal
    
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

