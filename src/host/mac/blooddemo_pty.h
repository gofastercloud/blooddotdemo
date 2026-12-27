#ifndef BLOODDEMO_PTY_H
#define BLOODDEMO_PTY_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Flat C-ABI status codes returned by blooddemo_pty_* entrypoints.
enum blooddemo_pty_status {
    BLOODDEMO_PTY_OK = 0,
    BLOODDEMO_PTY_INVALID_ARG = 1,
    BLOODDEMO_PTY_SPAWN_FAILED = 2,
    BLOODDEMO_PTY_IO_FAILED = 3,
    BLOODDEMO_PTY_TIMEOUT = 4,
};

// Child exit classification matching std.sys.Exit variants.
enum blooddemo_pty_exit_kind {
    BLOODDEMO_PTY_EXIT_CODE = 0,
    BLOODDEMO_PTY_EXIT_SIGNAL = 1,
    BLOODDEMO_PTY_EXIT_UNKNOWN = 2,
};

typedef struct blooddemo_pty_session blooddemo_pty_session_t;

// Spawn `program` attached to a new pseudo-terminal sized to `(cols, rows)`
// inside `cwd` with explicit allowlisted `envp` (ambient environ is never inherited).
int32_t blooddemo_pty_spawn(
    const char *program,
    const char *const *argv,
    const char *cwd,
    const char *const *envp,
    uint32_t cols,
    uint32_t rows,
    blooddemo_pty_session_t **out_session,
    char *err_buf,
    size_t err_cap);

// Poll and read available bytes from the PTY master within `timeout_ms`.
int32_t blooddemo_pty_read(
    blooddemo_pty_session_t *session,
    uint8_t *buf,
    size_t cap,
    uint32_t timeout_ms,
    size_t *out_read,
    bool *out_eof);

// Write all `len` bytes to the PTY master.
int32_t blooddemo_pty_write(
    blooddemo_pty_session_t *session,
    const uint8_t *buf,
    size_t len);

// Wait for the child process to exit and reap it.
int32_t blooddemo_pty_wait_exit(
    blooddemo_pty_session_t *session,
    int32_t *out_kind,
    uint8_t *out_val);

// Terminate the child process group immediately, reap it, and free `session`.
void blooddemo_pty_abort(blooddemo_pty_session_t *session);

// Close the PTY master, reap any remaining child, and free `session`.
void blooddemo_pty_close(blooddemo_pty_session_t *session);

#endif // BLOODDEMO_PTY_H
