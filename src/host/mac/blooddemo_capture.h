#ifndef BLOODDEMO_CAPTURE_H
#define BLOODDEMO_CAPTURE_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Flat C-ABI status codes returned by blooddemo_capture_* entrypoints.
enum blooddemo_capture_status {
    BLOODDEMO_CAPTURE_OK = 0,
    BLOODDEMO_CAPTURE_INVALID_ARG = 1,
    BLOODDEMO_CAPTURE_INVALID_SCOPE = 2,
    BLOODDEMO_CAPTURE_PERMISSION_DENIED = 3,
    BLOODDEMO_CAPTURE_NOT_FOUND = 4,
    BLOODDEMO_CAPTURE_UNSUPPORTED = 5,
    BLOODDEMO_CAPTURE_TIMEOUT = 6,
    BLOODDEMO_CAPTURE_BUFFER_TOO_SMALL = 7,
    BLOODDEMO_CAPTURE_INTERNAL_ERROR = 8,
};

// Non-prompting OS permission states for Screen Recording and Microphone.
enum blooddemo_permission_state {
    BLOODDEMO_PERMISSION_NOT_DETERMINED = 0,
    BLOODDEMO_PERMISSION_RESTRICTED = 1,
    BLOODDEMO_PERMISSION_DENIED = 2,
    BLOODDEMO_PERMISSION_AUTHORIZED = 3,
    BLOODDEMO_PERMISSION_UNSUPPORTED = 4,
};

// Pixel format identifier for 32-bit BGRA frames ('BGRA').
#define BLOODDEMO_PIXEL_FORMAT_BGRA8 UINT32_C(0x42475241)

typedef struct blooddemo_capture_permissions {
    int32_t screen_recording;
    int32_t microphone;
} blooddemo_capture_permissions_t;

// Fail-closed capture scope descriptor.
// At least one of `allow_window_id` (> 0) or `allow_app_bundle` (non-empty)
// must be supplied; unscoped requests are rejected.
typedef struct blooddemo_capture_scope {
    uint32_t allow_window_id;
    const char *allow_app_bundle;
    uint32_t target_width;
    uint32_t target_height;
    uint32_t fps;
} blooddemo_capture_scope_t;

// Caller-owned frame buffer and metadata populated by `blooddemo_capture_grab_frame`.
typedef struct blooddemo_capture_frame {
    uint32_t width;
    uint32_t height;
    uint32_t stride_bytes;
    uint32_t pixel_format;
    uint64_t pts_ns;
    uint64_t frame_index;
    uint8_t *pixels;
    size_t pixels_capacity;
    size_t pixels_written;
} blooddemo_capture_frame_t;

typedef struct blooddemo_capture_session blooddemo_capture_session_t;

// Query Screen Recording and Microphone authorisation without triggering OS prompts.
int32_t blooddemo_capture_permissions(blooddemo_capture_permissions_t *out_permissions);

// Open a scoped window capture session.
// Rejects unscoped requests with `BLOODDEMO_CAPTURE_INVALID_SCOPE`.
int32_t blooddemo_capture_open(
    const blooddemo_capture_scope_t *scope,
    blooddemo_capture_session_t **out_session);

// Copy the latest captured BGRA frame into `inout_frame->pixels`.
int32_t blooddemo_capture_grab_frame(
    blooddemo_capture_session_t *session,
    uint32_t timeout_ms,
    blooddemo_capture_frame_t *inout_frame);

// Stop capture and release session resources. Safe to call with NULL.
void blooddemo_capture_close(blooddemo_capture_session_t *session);

#endif // BLOODDEMO_CAPTURE_H
