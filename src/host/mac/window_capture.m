#include "blooddemo_capture.h"

#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <dispatch/dispatch.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

// Internal ObjC stream delegate; hidden visibility prevents symbol export.
__attribute__((visibility("hidden")))
@interface BlooddemoStreamDelegate : NSObject <SCStreamOutput, SCStreamDelegate>

- (instancetype)initWithSemaphore:(dispatch_semaphore_t)semaphore;
- (int32_t)copyLatestFrameWithTimeoutMs:(uint32_t)timeoutMs
                               outFrame:(blooddemo_capture_frame_t *)outFrame;
- (void)invalidate;

@end

@implementation BlooddemoStreamDelegate {
    pthread_mutex_t _lock;
    bool _lockInitialized;
    dispatch_semaphore_t _frameSemaphore;
    CVPixelBufferRef _latestBuffer;
    uint64_t _latestPtsNs;
    uint64_t _frameCounter;
    bool _stopped;
}

- (instancetype)initWithSemaphore:(dispatch_semaphore_t)semaphore {
    self = [super init];
    if (self != nil) {
        if (pthread_mutex_init(&_lock, NULL) != 0) {
            return nil;
        }
        _lockInitialized = true;
        _frameSemaphore = semaphore;
        _latestBuffer = NULL;
        _latestPtsNs = 0;
        _frameCounter = 0;
        _stopped = false;
    }
    return self;
}

- (void)dealloc {
    if (_lockInitialized) {
        [self invalidate];
        pthread_mutex_destroy(&_lock);
        _lockInitialized = false;
    }
}

- (void)invalidate {
    if (!_lockInitialized) {
        return;
    }
    pthread_mutex_lock(&_lock);
    _stopped = true;
    if (_latestBuffer != NULL) {
        CVPixelBufferRelease(_latestBuffer);
        _latestBuffer = NULL;
    }
    pthread_mutex_unlock(&_lock);
}

- (void)stream:(SCStream *)stream
didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer
        ofType:(SCStreamOutputType)type {
    (void)stream;
    if (type != SCStreamOutputTypeScreen || sampleBuffer == NULL) {
        return;
    }
    if (!CMSampleBufferDataIsReady(sampleBuffer)) {
        return;
    }

    CVImageBufferRef imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (imageBuffer == NULL) {
        return;
    }

    CMTime pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
    uint64_t ptsNs = 0;
    if (CMTIME_IS_VALID(pts) && pts.timescale > 0 && pts.value >= 0) {
        double seconds = CMTimeGetSeconds(pts);
        if (seconds >= 0.0) {
            ptsNs = (uint64_t)(seconds * 1000000000.0);
        }
    }

    CVPixelBufferRetain(imageBuffer);
    pthread_mutex_lock(&_lock);
    if (_stopped) {
        pthread_mutex_unlock(&_lock);
        CVPixelBufferRelease(imageBuffer);
        return;
    }
    if (_latestBuffer != NULL) {
        CVPixelBufferRelease(_latestBuffer);
    }
    _latestBuffer = imageBuffer;
    _latestPtsNs = ptsNs;
    _frameCounter += 1;
    pthread_mutex_unlock(&_lock);

    dispatch_semaphore_signal(_frameSemaphore);
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    (void)stream;
    (void)error;
    pthread_mutex_lock(&_lock);
    _stopped = true;
    pthread_mutex_unlock(&_lock);
    dispatch_semaphore_signal(_frameSemaphore);
}

- (int32_t)copyLatestFrameWithTimeoutMs:(uint32_t)timeoutMs
                               outFrame:(blooddemo_capture_frame_t *)outFrame {
    dispatch_time_t deadline = timeoutMs == 0
        ? DISPATCH_TIME_NOW
        : dispatch_time(DISPATCH_TIME_NOW, (int64_t)timeoutMs * NSEC_PER_MSEC);

    pthread_mutex_lock(&_lock);
    CVPixelBufferRef pixelBuffer = _latestBuffer;
    bool stopped = _stopped;
    if (pixelBuffer == NULL && !stopped) {
        pthread_mutex_unlock(&_lock);
        if (dispatch_semaphore_wait(_frameSemaphore, deadline) != 0) {
            return BLOODDEMO_CAPTURE_TIMEOUT;
        }
        pthread_mutex_lock(&_lock);
        pixelBuffer = _latestBuffer;
        stopped = _stopped;
    }

    if (stopped || pixelBuffer == NULL) {
        pthread_mutex_unlock(&_lock);
        return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
    }

    CVPixelBufferRetain(pixelBuffer);
    uint64_t ptsNs = _latestPtsNs;
    uint64_t frameIdx = _frameCounter;
    pthread_mutex_unlock(&_lock);

    CVReturn lockRc = CVPixelBufferLockBaseAddress(pixelBuffer, kCVPixelBufferLock_ReadOnly);
    if (lockRc != kCVReturnSuccess) {
        CVPixelBufferRelease(pixelBuffer);
        return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
    }

    uint32_t width = (uint32_t)CVPixelBufferGetWidth(pixelBuffer);
    uint32_t height = (uint32_t)CVPixelBufferGetHeight(pixelBuffer);
    size_t srcStride = CVPixelBufferGetBytesPerRow(pixelBuffer);
    size_t dstStride = (size_t)width * 4u;
    size_t requiredBytes = dstStride * (size_t)height;

    outFrame->width = width;
    outFrame->height = height;
    outFrame->stride_bytes = (uint32_t)dstStride;
    outFrame->pixel_format = BLOODDEMO_PIXEL_FORMAT_BGRA8;
    outFrame->pts_ns = ptsNs;
    outFrame->frame_index = frameIdx;

    if (outFrame->pixels_capacity < requiredBytes || outFrame->pixels == NULL) {
        outFrame->pixels_written = requiredBytes;
        CVPixelBufferUnlockBaseAddress(pixelBuffer, kCVPixelBufferLock_ReadOnly);
        CVPixelBufferRelease(pixelBuffer);
        return BLOODDEMO_CAPTURE_BUFFER_TOO_SMALL;
    }

    const uint8_t *srcBase = (const uint8_t *)CVPixelBufferGetBaseAddress(pixelBuffer);
    if (srcBase == NULL || srcStride < dstStride) {
        CVPixelBufferUnlockBaseAddress(pixelBuffer, kCVPixelBufferLock_ReadOnly);
        CVPixelBufferRelease(pixelBuffer);
        return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
    }

    for (uint32_t y = 0; y < height; y++) {
        memcpy(outFrame->pixels + (size_t)y * dstStride,
               srcBase + (size_t)y * srcStride,
               dstStride);
    }
    outFrame->pixels_written = requiredBytes;

    CVPixelBufferUnlockBaseAddress(pixelBuffer, kCVPixelBufferLock_ReadOnly);
    CVPixelBufferRelease(pixelBuffer);
    return BLOODDEMO_CAPTURE_OK;
}

@end

struct blooddemo_capture_session {
    void *stream_ref;
    void *delegate_ref;
    void *queue_ref;
};

static int32_t map_av_auth_status(AVAuthorizationStatus status) {
    switch (status) {
        case AVAuthorizationStatusNotDetermined:
            return BLOODDEMO_PERMISSION_NOT_DETERMINED;
        case AVAuthorizationStatusRestricted:
            return BLOODDEMO_PERMISSION_RESTRICTED;
        case AVAuthorizationStatusDenied:
            return BLOODDEMO_PERMISSION_DENIED;
        case AVAuthorizationStatusAuthorized:
            return BLOODDEMO_PERMISSION_AUTHORIZED;
    }
    return BLOODDEMO_PERMISSION_NOT_DETERMINED;
}

static bool scope_is_valid(const blooddemo_capture_scope_t *scope) {
    if (scope == NULL) {
        return false;
    }
    bool hasWindowId = (scope->allow_window_id != 0);
    bool hasBundle = (scope->allow_app_bundle != NULL && scope->allow_app_bundle[0] != '\0');
    return hasWindowId || hasBundle;
}

static SCWindow *select_scoped_window(
    NSArray<SCWindow *> *windows,
    uint32_t allowWindowId,
    NSString *allowAppBundle) API_AVAILABLE(macos(12.3)) {
    bool hasWindowId = (allowWindowId != 0);
    bool hasBundle = (allowAppBundle != nil && allowAppBundle.length > 0);
    if (!hasWindowId && !hasBundle) {
        return nil;
    }

    for (SCWindow *win in windows) {
        if (hasWindowId && win.windowID != (CGWindowID)allowWindowId) {
            continue;
        }
        if (hasBundle) {
            NSString *winBundle = win.owningApplication.bundleIdentifier;
            if (winBundle == nil || ![winBundle isEqualToString:allowAppBundle]) {
                continue;
            }
        }
        return win;
    }
    return nil;
}

int32_t blooddemo_capture_permissions(blooddemo_capture_permissions_t *out_permissions) {
    if (out_permissions == NULL) {
        return BLOODDEMO_CAPTURE_INVALID_ARG;
    }

    // CGPreflightScreenCaptureAccess never triggers an interactive OS consent prompt.
    bool screenGranted = CGPreflightScreenCaptureAccess();
    out_permissions->screen_recording = screenGranted
        ? BLOODDEMO_PERMISSION_AUTHORIZED
        : BLOODDEMO_PERMISSION_DENIED;

    AVAuthorizationStatus micStatus =
        [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
    out_permissions->microphone = map_av_auth_status(micStatus);

    return BLOODDEMO_CAPTURE_OK;
}

int32_t blooddemo_capture_open(
    const blooddemo_capture_scope_t *scope,
    blooddemo_capture_session_t **out_session) {
    if (out_session != NULL) {
        *out_session = NULL;
    }
    if (scope == NULL || out_session == NULL) {
        return BLOODDEMO_CAPTURE_INVALID_ARG;
    }
    if (!scope_is_valid(scope)) {
        return BLOODDEMO_CAPTURE_INVALID_SCOPE;
    }

    if (@available(macOS 12.3, *)) {
        // Fail closed before touching SCShareableContent so doctor/unauthorised calls never prompt.
        if (!CGPreflightScreenCaptureAccess()) {
            return BLOODDEMO_CAPTURE_PERMISSION_DENIED;
        }

        // Copy scope fields before the async call so a timeout never leaves a dangling pointer.
        uint32_t allowWindowId = scope->allow_window_id;
        bool hasBundle = (scope->allow_app_bundle != NULL && scope->allow_app_bundle[0] != '\0');
        NSString *allowAppBundle = hasBundle
            ? [NSString stringWithUTF8String:scope->allow_app_bundle]
            : nil;
        if (hasBundle && allowAppBundle == nil) {
            return BLOODDEMO_CAPTURE_INVALID_SCOPE;
        }

        __block SCWindow *matchedWindow = nil;
        __block NSError *contentError = nil;
        dispatch_semaphore_t contentSem = dispatch_semaphore_create(0);

        [SCShareableContent getShareableContentExcludingDesktopWindows:YES
                                                  onScreenWindowsOnly:YES
                                                    completionHandler:^(SCShareableContent *content, NSError *error) {
            if (error != nil) {
                contentError = error;
            } else if (content != nil) {
                matchedWindow = select_scoped_window(content.windows, allowWindowId, allowAppBundle);
            }
            dispatch_semaphore_signal(contentSem);
        }];

        dispatch_time_t contentTimeout = dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC);
        if (dispatch_semaphore_wait(contentSem, contentTimeout) != 0) {
            return BLOODDEMO_CAPTURE_TIMEOUT;
        }
        if (contentError != nil) {
            return BLOODDEMO_CAPTURE_PERMISSION_DENIED;
        }
        if (matchedWindow == nil) {
            return BLOODDEMO_CAPTURE_NOT_FOUND;
        }

        blooddemo_capture_session_t *session = calloc(1, sizeof(blooddemo_capture_session_t));
        if (session == NULL) {
            return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
        }

        SCContentFilter *filter = [[SCContentFilter alloc] initWithDesktopIndependentWindow:matchedWindow];
        SCStreamConfiguration *config = [[SCStreamConfiguration alloc] init];
        // System cursor is always excluded so blood.demo renders its own animated cursor.
        config.showsCursor = NO;
        config.pixelFormat = kCVPixelFormatType_32BGRA;
        config.queueDepth = 3;

        size_t width = scope->target_width > 0
            ? (size_t)scope->target_width
            : (size_t)matchedWindow.frame.size.width;
        size_t height = scope->target_height > 0
            ? (size_t)scope->target_height
            : (size_t)matchedWindow.frame.size.height;
        config.width = width > 0 ? width : 1;
        config.height = height > 0 ? height : 1;

        uint32_t fps = scope->fps > 0 ? scope->fps : 60;
        config.minimumFrameInterval = CMTimeMake(1, (int32_t)fps);

        dispatch_semaphore_t frameSem = dispatch_semaphore_create(0);
        BlooddemoStreamDelegate *delegate =
            [[BlooddemoStreamDelegate alloc] initWithSemaphore:frameSem];
        if (delegate == nil) {
            free(session);
            return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
        }
        dispatch_queue_t sampleQueue =
            dispatch_queue_create("dev.blooddotdemo.capture.sample", DISPATCH_QUEUE_SERIAL);

        SCStream *stream = [[SCStream alloc] initWithFilter:filter
                                              configuration:config
                                                   delegate:delegate];
        NSError *outputError = nil;
        if (![stream addStreamOutput:delegate
                                type:SCStreamOutputTypeScreen
                  sampleHandlerQueue:sampleQueue
                               error:&outputError]) {
            (void)outputError;
            [delegate invalidate];
            free(session);
            return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
        }

        __block NSError *startError = nil;
        dispatch_semaphore_t startSem = dispatch_semaphore_create(0);
        [stream startCaptureWithCompletionHandler:^(NSError *error) {
            startError = error;
            dispatch_semaphore_signal(startSem);
        }];

        dispatch_time_t startTimeout = dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC);
        if (dispatch_semaphore_wait(startSem, startTimeout) != 0 || startError != nil) {
            [delegate invalidate];
            free(session);
            return startError != nil ? BLOODDEMO_CAPTURE_INTERNAL_ERROR : BLOODDEMO_CAPTURE_TIMEOUT;
        }

        session->stream_ref = (void *)CFBridgingRetain(stream);
        session->delegate_ref = (void *)CFBridgingRetain(delegate);
        session->queue_ref = (void *)CFBridgingRetain(sampleQueue);
        *out_session = session;
        return BLOODDEMO_CAPTURE_OK;
    }

    return BLOODDEMO_CAPTURE_UNSUPPORTED;
}

int32_t blooddemo_capture_grab_frame(
    blooddemo_capture_session_t *session,
    uint32_t timeout_ms,
    blooddemo_capture_frame_t *inout_frame) {
    if (session == NULL || inout_frame == NULL) {
        return BLOODDEMO_CAPTURE_INVALID_ARG;
    }
    BlooddemoStreamDelegate *delegate =
        (__bridge BlooddemoStreamDelegate *)session->delegate_ref;
    if (delegate == nil) {
        return BLOODDEMO_CAPTURE_INTERNAL_ERROR;
    }
    return [delegate copyLatestFrameWithTimeoutMs:timeout_ms outFrame:inout_frame];
}

void blooddemo_capture_close(blooddemo_capture_session_t *session) {
    if (session == NULL) {
        return;
    }

    if (@available(macOS 12.3, *)) {
        SCStream *stream = (__bridge_transfer SCStream *)session->stream_ref;
        BlooddemoStreamDelegate *delegate =
            (__bridge_transfer BlooddemoStreamDelegate *)session->delegate_ref;
        dispatch_queue_t queue = (__bridge_transfer dispatch_queue_t)session->queue_ref;
        (void)queue;

        session->stream_ref = NULL;
        session->delegate_ref = NULL;
        session->queue_ref = NULL;

        if (stream != nil) {
            dispatch_semaphore_t stopSem = dispatch_semaphore_create(0);
            [stream stopCaptureWithCompletionHandler:^(NSError *error) {
                (void)error;
                dispatch_semaphore_signal(stopSem);
            }];
            dispatch_time_t stopTimeout = dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC);
            (void)dispatch_semaphore_wait(stopSem, stopTimeout);
            if (delegate != nil) {
                NSError *removeErr = nil;
                [stream removeStreamOutput:delegate type:SCStreamOutputTypeScreen error:&removeErr];
                (void)removeErr;
            }
        }
        if (delegate != nil) {
            [delegate invalidate];
        }
    }

    free(session);
}
