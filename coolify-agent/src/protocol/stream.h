#ifndef CWP_STREAM_H
#define CWP_STREAM_H

#include "../../include/cwp.h"
#include "../types.h"

struct cwp_stream {
    uint32_t stream_id;
    uint32_t next_sequence;
    uint32_t window_available;
    uint8_t open;
};

struct cwp_stream_table {
    struct cwp_stream streams[CWP_MAX_STREAMS];
};

void cwp_stream_table_init(struct cwp_stream_table *table);
int cwp_stream_open(struct cwp_stream_table *table, uint32_t stream_id);
int cwp_stream_close(struct cwp_stream_table *table, uint32_t stream_id);
struct cwp_stream *cwp_stream_find(struct cwp_stream_table *table, uint32_t stream_id);
int cwp_stream_next_sequence(struct cwp_stream_table *table, uint32_t stream_id, uint32_t *sequence);

#endif
