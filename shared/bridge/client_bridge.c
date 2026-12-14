#define _POSIX_C_SOURCE 200809L
#include "client_bridge.h"

#include <errno.h>
#include <limits.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    const char *const *paths;
    uint32_t count;
    const char *destination;
    FILE *file;
    uint32_t index;
} c1_files;

static void close_input(c1_files *files) {
    if (files->file) fclose(files->file);
    files->file = NULL;
}

static wnpd_status load_input(void *context, uint32_t index, uint8_t *data, size_t capacity, size_t *used) {
    c1_files *files = context;
    if (index >= files->count || !files->paths[index] || !used) return WNPD_INPUT_UNAVAILABLE;
    if (!data) {
        close_input(files);
        files->file = fopen(files->paths[index], "rb");
        files->index = index;
        if (!files->file || fseek(files->file, 0, SEEK_END) != 0) {
            close_input(files);
            return WNPD_INPUT_UNAVAILABLE;
        }
        long length = ftell(files->file);
        if (length <= 0 || fseek(files->file, 0, SEEK_SET) != 0) {
            close_input(files);
            return WNPD_INPUT_UNAVAILABLE;
        }
        *used = (size_t)length;
        return WNPD_OK;
    }
    if (!files->file || files->index != index) return WNPD_INPUT_UNAVAILABLE;
    *used = fread(data, 1, capacity, files->file);
    bool complete = *used == capacity && fgetc(files->file) == EOF && !ferror(files->file);
    close_input(files);
    return complete ? WNPD_OK : WNPD_INPUT_UNAVAILABLE;
}

static wnpd_status publish_file(void *context, uint32_t index, const uint8_t *data, size_t length,
                                wnpd_result result) {
    c1_files *files = context;
    const char *extension = result.format == WNPD_JPEG ? "jpg" :
        result.format == WNPD_PNG ? "png" : result.format == WNPD_WEBP ? "webp" : NULL;
    if (!files->destination || !extension || index >= files->count) return WNPD_PUBLISH_FAILED;
    char temp[PATH_MAX], final[PATH_MAX];
    int a = snprintf(temp, sizeof(temp), "%s/.pending-XXXXXX", files->destination);
    int b = snprintf(final, sizeof(final), "%s/%03u.%s", files->destination, index + 1, extension);
    if (a < 0 || a >= (int)sizeof(temp) || b < 0 || b >= (int)sizeof(final)) return WNPD_PUBLISH_FAILED;
    int fd = mkstemp(temp);
    if (fd < 0) return WNPD_PUBLISH_FAILED;
    bool ok = true;
    size_t written = 0;
    while (written < length) {
        ssize_t n = write(fd, data + written, length - written);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { ok = false; break; }
        written += (size_t)n;
    }
    if (ok && fsync(fd) != 0) ok = false;
    if (close(fd) != 0) ok = false;
    if (ok && link(temp, final) != 0) ok = false; /* atomically publish without replacing any copy */
    unlink(temp);
    return ok ? WNPD_OK : WNPD_PUBLISH_FAILED;
}

static c1_reply reply_handle(wnpd_handle handle) {
    return (c1_reply){{handle.code, handle.id}};
}
static c1_reply reply_image(wnpd_result image) {
    return (c1_reply){{image.code, image.format, image.width, image.height, image.bytes, image.pages}};
}
static c1_reply reply_code(wnpd_status code) { return (c1_reply){{code}}; }

c1_reply c1_call(uint32_t op, uint64_t handle, uint32_t a, uint32_t b, uint32_t c,
                 const uint8_t *data, size_t length, const char *const *paths, uint32_t count,
                 const char *destination) {
    switch (op) {
    case C1_CAPS: {
        wnpd_caps cap = wnpd_capabilities();
        return (c1_reply){{0, cap.max_edge, cap.max_pixels, cap.max_input_bytes, cap.max_raw_bytes,
                          cap.max_items, cap.max_pdf_bytes, wnpd_abi_version(), wnpd_core_version()}};
    }
    case C1_OPEN: return reply_handle(wnpd_session_open(data, length));
    case C1_OPEN_RGBA:
        if (a > UINT32_MAX / 4) return reply_code(WNPD_INVALID_ARGUMENT);
        return reply_handle(wnpd_session_open_rgba(data, length, a, b, (size_t)a * 4, 1, c, WNPD_COLOR_SRGB, NULL, 0));
    case C1_SESSION: return reply_image(wnpd_session_info(handle));
    case C1_EDIT_SET: return reply_code(wnpd_edit_set(handle, a, data, length));
    case C1_EDIT_STEP: return reply_code(wnpd_edit_step(handle, a));
    case C1_EDIT_STATE: {
        wnpd_edit edit = wnpd_edit_state(handle);
        return (c1_reply){{edit.code, edit.can_undo, edit.can_redo}};
    }
    case C1_PREPARE_CURRENT: return reply_handle(wnpd_prepare_current(handle, a, b));
    case C1_PREPARE_IMAGE: return reply_handle(wnpd_prepare_image(handle, a, b, data, length));
    case C1_PREPARE_PDF: return reply_handle(wnpd_prepare_pdf(data, length, (wnpd_limits){0}));
    case C1_PREPARE_BATCH: return reply_handle(wnpd_prepare_batch(a, data, length, (wnpd_limits){0}));
    case C1_RUN_IMAGE: return reply_code(wnpd_job_run(handle, NULL, NULL, NULL));
    case C1_RUN_PDF:
    case C1_RUN_BATCH: {
        if (!paths || !count || (op == C1_RUN_BATCH && !destination)) return reply_code(WNPD_INVALID_ARGUMENT);
        c1_files files = {paths, count, destination, NULL, 0};
        wnpd_status code = wnpd_job_run(handle, &files, load_input, op == C1_RUN_BATCH ? publish_file : NULL);
        close_input(&files);
        return reply_code(code);
    }
    case C1_POLL: {
        wnpd_progress p = wnpd_job_poll(handle);
        return (c1_reply){{p.code,p.state,p.phase,p.completed,p.total,p.error,p.batch_state,p.published_bytes}};
    }
    case C1_CANCEL: return reply_code(wnpd_job_cancel(handle));
    case C1_RESULT: return reply_image(wnpd_job_result(handle, a));
    case C1_ITEM: {
        wnpd_item item = wnpd_job_item(handle, a);
        return (c1_reply){{item.code,item.outcome,item.error,item.image.format,
                           item.image.width,item.image.height,item.image.bytes}};
    }
    case C1_RELEASE: return reply_code(wnpd_release(handle));
    default: return reply_code(WNPD_INVALID_ARGUMENT);
    }
}

wnpd_copied c1_read(uint64_t job, uint32_t slot, uint8_t *bytes, size_t length) {
    return wnpd_job_copy(job, slot, 0, bytes, length);
}
uint64_t c1_value(c1_reply reply, uint32_t index) {
    return index < 12 ? reply.values[index] : 0;
}
