#include "blooddemo_capture.h"

int32_t blooddemo_capture_permissions(blooddemo_capture_permissions_t *out_permissions) {
    if (out_permissions == NULL) {
        return BLOODDEMO_CAPTURE_INVALID_ARG;
    }
    out_permissions->screen_recording = BLOODDEMO_PERMISSION_UNSUPPORTED;
    out_permissions->microphone = BLOODDEMO_PERMISSION_UNSUPPORTED;
    return BLOODDEMO_CAPTURE_UNSUPPORTED;
}

int32_t blooddemo_capture_open(
    const blooddemo_capture_scope_t *scope,
    blooddemo_capture_session_t **out_session) {
    (void)scope;
    if (out_session != NULL) {
        *out_session = NULL;
    }
    return BLOODDEMO_CAPTURE_UNSUPPORTED;
}

int32_t blooddemo_capture_grab_frame(
    blooddemo_capture_session_t *session,
    uint32_t timeout_ms,
    blooddemo_capture_frame_t *inout_frame) {
    (void)session;
    (void)timeout_ms;
    if (inout_frame != NULL) {
        inout_frame->pixels_written = 0;
    }
    return BLOODDEMO_CAPTURE_UNSUPPORTED;
}

void blooddemo_capture_close(blooddemo_capture_session_t *session) {
    (void)session;
}
