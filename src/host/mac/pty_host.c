#if defined(__linux__) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif

#include "blooddemo_pty.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <poll.h>
#if defined(__APPLE__)
#include <util.h>
#elif defined(__linux__)
#include <pty.h>
#else
#error "Unsupported POSIX platform for blooddemo PTY host"
#endif
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

struct blooddemo_pty_session {
    int master_fd;
    pid_t pid;
    bool exited;
    int exit_status;
    bool eof;
};

static void write_err(char *err_buf, size_t err_cap, const char *msg) {
    if (err_buf == NULL || err_cap == 0) {
        return;
    }
    if (msg == NULL) {
        err_buf[0] = '\0';
        return;
    }
    snprintf(err_buf, err_cap, "%s", msg);
}

static const char *find_env_value(const char *const *envp, const char *key) {
    if (envp == NULL || key == NULL) {
        return NULL;
    }
    size_t klen = strlen(key);
    for (size_t i = 0; envp[i] != NULL; i++) {
        if (strncmp(envp[i], key, klen) == 0 && envp[i][klen] == '=') {
            return envp[i] + klen + 1;
        }
    }
    return NULL;
}

static bool resolve_program_path(
    const char *program,
    const char *const *envp,
    char *out_path,
    size_t out_cap) {
    if (program == NULL || program[0] == '\0' || out_cap == 0) {
        return false;
    }
    if (strchr(program, '/') != NULL) {
        if (strlen(program) >= out_cap) {
            return false;
        }
        snprintf(out_path, out_cap, "%s", program);
        return access(out_path, X_OK) == 0;
    }
    const char *path_env = find_env_value(envp, "PATH");
    if (path_env == NULL || path_env[0] == '\0') {
        return false;
    }
    const char *p = path_env;
    while (*p != '\0') {
        const char *colon = strchr(p, ':');
        size_t dir_len = (colon != NULL) ? (size_t)(colon - p) : strlen(p);
        if (dir_len > 0) {
            int n = snprintf(out_path, out_cap, "%.*s/%s", (int)dir_len, p, program);
            if (n > 0 && (size_t)n < out_cap && access(out_path, X_OK) == 0) {
                return true;
            }
        }
        if (colon == NULL) {
            break;
        }
        p = colon + 1;
    }
    return false;
}

static void set_cloexec(int fd) {
    int flags = fcntl(fd, F_GETFD);
    if (flags >= 0) {
        (void)fcntl(fd, F_SETFD, flags | FD_CLOEXEC);
    }
}

static void set_nonblock(int fd) {
    int flags = fcntl(fd, F_GETFL);
    if (flags >= 0) {
        (void)fcntl(fd, F_SETFL, flags | O_NONBLOCK);
    }
}

int32_t blooddemo_pty_spawn(
    const char *program,
    const char *const *argv,
    const char *cwd,
    const char *const *envp,
    uint32_t cols,
    uint32_t rows,
    blooddemo_pty_session_t **out_session,
    char *err_buf,
    size_t err_cap) {
    if (out_session != NULL) {
        *out_session = NULL;
    }
    write_err(err_buf, err_cap, "");
    if (program == NULL || program[0] == '\0' || argv == NULL || argv[0] == NULL ||
        cwd == NULL || cwd[0] == '\0' || envp == NULL || cols == 0 || rows == 0 ||
        cols > UINT16_MAX || rows > UINT16_MAX || out_session == NULL) {
        write_err(err_buf, err_cap, "invalid pty spawn arguments");
        return BLOODDEMO_PTY_INVALID_ARG;
    }

    char resolved[PATH_MAX];
    if (!resolve_program_path(program, envp, resolved, sizeof(resolved))) {
        write_err(err_buf, err_cap, "program not found or not executable");
        return BLOODDEMO_PTY_SPAWN_FAILED;
    }

    struct winsize ws;
    memset(&ws, 0, sizeof(ws));
    ws.ws_col = (unsigned short)cols;
    ws.ws_row = (unsigned short)rows;

    int master_fd = -1;
    int slave_fd = -1;
    if (openpty(&master_fd, &slave_fd, NULL, NULL, &ws) != 0) {
        write_err(err_buf, err_cap, strerror(errno));
        return BLOODDEMO_PTY_SPAWN_FAILED;
    }
    set_cloexec(master_fd);
    set_cloexec(slave_fd);
    set_nonblock(master_fd);

    blooddemo_pty_session_t *session = calloc(1, sizeof(blooddemo_pty_session_t));
    if (session == NULL) {
        close(master_fd);
        close(slave_fd);
        write_err(err_buf, err_cap, "out of memory");
        return BLOODDEMO_PTY_SPAWN_FAILED;
    }

    pid_t pid = fork();
    if (pid < 0) {
        int saved = errno;
        close(master_fd);
        close(slave_fd);
        free(session);
        write_err(err_buf, err_cap, strerror(saved));
        return BLOODDEMO_PTY_SPAWN_FAILED;
    }

    if (pid == 0) {
        close(master_fd);
        if (setsid() < 0) {
            _exit(127);
        }
        if (ioctl(slave_fd, TIOCSCTTY, 0) < 0) {
            _exit(127);
        }
        (void)ioctl(slave_fd, TIOCSWINSZ, &ws);
        if (dup2(slave_fd, STDIN_FILENO) < 0 ||
            dup2(slave_fd, STDOUT_FILENO) < 0 ||
            dup2(slave_fd, STDERR_FILENO) < 0) {
            _exit(127);
        }
        if (slave_fd > STDERR_FILENO) {
            close(slave_fd);
        }
        if (chdir(cwd) != 0) {
            _exit(127);
        }
        signal(SIGPIPE, SIG_DFL);
        execve(resolved, (char *const *)argv, (char *const *)envp);
        _exit(127);
    }

    close(slave_fd);
    session->master_fd = master_fd;
    session->pid = pid;
    session->exited = false;
    session->exit_status = 0;
    session->eof = false;
    *out_session = session;
    return BLOODDEMO_PTY_OK;
}

int32_t blooddemo_pty_read(
    blooddemo_pty_session_t *session,
    uint8_t *buf,
    size_t cap,
    uint32_t timeout_ms,
    size_t *out_read,
    bool *out_eof) {
    if (session == NULL || buf == NULL || cap == 0 || out_read == NULL || out_eof == NULL) {
        return BLOODDEMO_PTY_INVALID_ARG;
    }
    *out_read = 0;
    if (session->eof || session->master_fd < 0) {
        *out_eof = true;
        return BLOODDEMO_PTY_OK;
    }
    *out_eof = false;

    struct pollfd pfd;
    pfd.fd = session->master_fd;
    pfd.events = POLLIN;
    pfd.revents = 0;

    int wait_ms = (timeout_ms > (uint32_t)INT_MAX) ? INT_MAX : (int)timeout_ms;
    int prc = poll(&pfd, 1, wait_ms);
    if (prc == 0) {
        return BLOODDEMO_PTY_OK;
    }
    if (prc < 0) {
        if (errno == EINTR) {
            return BLOODDEMO_PTY_OK;
        }
        return BLOODDEMO_PTY_IO_FAILED;
    }

    ssize_t n = read(session->master_fd, buf, cap);
    if (n > 0) {
        *out_read = (size_t)n;
        return BLOODDEMO_PTY_OK;
    }
    if (n == 0) {
        session->eof = true;
        *out_eof = true;
        return BLOODDEMO_PTY_OK;
    }
    if (errno == EIO) {
        session->eof = true;
        *out_eof = true;
        return BLOODDEMO_PTY_OK;
    }
    if (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR) {
        if ((pfd.revents & POLLHUP) != 0 && (pfd.revents & POLLIN) == 0) {
            session->eof = true;
            *out_eof = true;
        }
        return BLOODDEMO_PTY_OK;
    }
    return BLOODDEMO_PTY_IO_FAILED;
}

int32_t blooddemo_pty_write(
    blooddemo_pty_session_t *session,
    const uint8_t *buf,
    size_t len) {
    if (session == NULL || session->master_fd < 0 || (len > 0 && buf == NULL)) {
        return BLOODDEMO_PTY_INVALID_ARG;
    }
    size_t written = 0;
    while (written < len) {
        ssize_t n = write(session->master_fd, buf + written, len - written);
        if (n > 0) {
            written += (size_t)n;
            continue;
        }
        if (n < 0 && errno == EINTR) {
            continue;
        }
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            struct pollfd pfd;
            pfd.fd = session->master_fd;
            pfd.events = POLLOUT;
            pfd.revents = 0;
            int prc = poll(&pfd, 1, 1000);
            if (prc < 0 && errno != EINTR) {
                return BLOODDEMO_PTY_IO_FAILED;
            }
            continue;
        }
        return BLOODDEMO_PTY_IO_FAILED;
    }
    return BLOODDEMO_PTY_OK;
}

int32_t blooddemo_pty_wait_exit(
    blooddemo_pty_session_t *session,
    int32_t *out_kind,
    uint8_t *out_val) {
    if (session == NULL || out_kind == NULL || out_val == NULL) {
        return BLOODDEMO_PTY_INVALID_ARG;
    }
    if (!session->exited && session->pid > 0) {
        int status = 0;
        pid_t w;
        do {
            w = waitpid(session->pid, &status, 0);
        } while (w < 0 && errno == EINTR);
        if (w < 0) {
            return BLOODDEMO_PTY_IO_FAILED;
        }
        session->exited = true;
        session->exit_status = status;
    }
    if (WIFEXITED(session->exit_status)) {
        *out_kind = BLOODDEMO_PTY_EXIT_CODE;
        *out_val = (uint8_t)WEXITSTATUS(session->exit_status);
    } else if (WIFSIGNALED(session->exit_status)) {
        *out_kind = BLOODDEMO_PTY_EXIT_SIGNAL;
        *out_val = (uint8_t)WTERMSIG(session->exit_status);
    } else {
        *out_kind = BLOODDEMO_PTY_EXIT_UNKNOWN;
        *out_val = 0;
    }
    return BLOODDEMO_PTY_OK;
}

void blooddemo_pty_abort(blooddemo_pty_session_t *session) {
    if (session == NULL) {
        return;
    }
    if (!session->exited && session->pid > 0) {
        (void)kill(-session->pid, SIGKILL);
        (void)kill(session->pid, SIGKILL);
        int status = 0;
        pid_t w;
        do {
            w = waitpid(session->pid, &status, 0);
        } while (w < 0 && errno == EINTR);
        session->exited = true;
        session->exit_status = status;
    }
    if (session->master_fd >= 0) {
        close(session->master_fd);
        session->master_fd = -1;
    }
    free(session);
}

void blooddemo_pty_close(blooddemo_pty_session_t *session) {
    blooddemo_pty_abort(session);
}
