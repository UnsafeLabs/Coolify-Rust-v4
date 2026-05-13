#ifndef CWP_FRAME_H
#define CWP_FRAME_H

#include "../../include/cwp.h"
#include "../types.h"

struct cwp_frame {
    uint16_t frame_type;
    uint32_t stream_id;
    uint32_t payload_length;
    uint32_t sequence_number;
    uint64_t timestamp_us;
    const uint8_t *payload;
};

size_t cwp_frame_wire_len(uint32_t payload_length);
int cwp_frame_serialize(const struct cwp_frame *frame, uint8_t *out, size_t out_len, size_t *written);
int cwp_frame_parse(const uint8_t *wire, size_t wire_len, struct cwp_frame *frame, size_t *consumed);
int cwp_frame_type_known(uint16_t frame_type);

#endif
