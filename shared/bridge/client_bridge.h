#ifndef PRIVATE_DOCS_CLIENT_BRIDGE_H
#define PRIVATE_DOCS_CLIENT_BRIDGE_H
#include "wanning_privatedocs.h"
#ifdef __cplusplus
extern "C" {
#endif

/* Shared transport for the three platform bindings. The wnpd ABI owns processing. */
enum c1_operation {
    C1_CAPS, C1_OPEN, C1_OPEN_RGBA, C1_SESSION, C1_EDIT_SET, C1_EDIT_STEP, C1_EDIT_STATE,
    C1_PREPARE_CURRENT, C1_PREPARE_PDF, C1_PREPARE_BATCH, C1_RUN_IMAGE, C1_RUN_PDF, C1_RUN_BATCH,
    C1_POLL, C1_CANCEL, C1_RESULT, C1_ITEM, C1_RELEASE, C1_PREPARE_IMAGE
};

typedef struct { uint64_t values[12]; } c1_reply;
c1_reply c1_call(uint32_t op, uint64_t handle, uint32_t a, uint32_t b, uint32_t c,
                 const uint8_t *data, size_t length, const char *const *paths, uint32_t count,
                 const char *destination);
wnpd_copied c1_read(uint64_t job, uint32_t slot, uint8_t *bytes, size_t length);
uint64_t c1_value(c1_reply reply, uint32_t index);

#ifdef __cplusplus
}
#endif
#endif
