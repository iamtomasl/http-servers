# HTTP servers in x86-64 assembly

A series of minimal HTTP servers written in x86-64 assembly for Linux, each
built on a different concurrency model, in order of increasing difficulty. The
HTTP side is deliberately trivial: every request is read until `\r\n\r\n` and
answered with the same fixed response. The point is the server models, not the
protocol. Each stage is self-contained: no libc, no shared code, raw syscalls
only.

## Stages

| Stage                  | Model                                                  |
|------------------------|--------------------------------------------------------|
| `01-blocking`          | One connection at a time, blocking I/O                 |
| `02-fork`              | One process per connection (`fork`)                    |
| `03-prefork`           | Fixed pool of processes, each blocking in `accept`     |
| `04-thread-per-conn`   | One thread per connection (raw `clone`)                |
| `05-poll`              | Single-threaded event loop with `poll`                 |
| `06-epoll`             | Single-threaded event loop with `epoll`                |
| `07-epoll-per-core`    | One `epoll` loop per pinned core (`SO_REUSEPORT`)      |
| `08-io_uring`          | Single-threaded completion loop with `io_uring`        |
| `09-io_uring-per-core` | One `io_uring` per pinned core (`SO_REUSEPORT`)        |

## Building and running

Requires NASM 3.x and GNU `ld` on x86-64 Linux.

```sh
make                   # build every stage into build/<stage>/server
make run-01-blocking   # build and run one stage
make clean             # remove build/
```
 
Each server listens on `127.0.0.1:8080`:
 
```sh
curl -i http://127.0.0.1:8080/
```

