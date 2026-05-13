#include "stream.h"

void cwp_stream_table_init(struct cwp_stream_table *table)
{
    if (table == CWP_NULL) {
        return;
    }

    for (uint32_t i = 0u; i < CWP_MAX_STREAMS; i++) {
        table->streams[i].stream_id = 0u;
        table->streams[i].next_sequence = 1u;
        table->streams[i].window_available = 1024u * 1024u;
        table->streams[i].open = 0u;
    }

    table->streams[0].stream_id = CWP_CONTROL_STREAM_ID;
    table->streams[0].open = 1u;
}

int cwp_stream_open(struct cwp_stream_table *table, uint32_t stream_id)
{
    if (table == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (cwp_stream_find(table, stream_id) != CWP_NULL) {
        return CWP_ERR_PROTOCOL;
    }

    for (uint32_t i = 0u; i < CWP_MAX_STREAMS; i++) {
        if (!table->streams[i].open) {
            table->streams[i].stream_id = stream_id;
            table->streams[i].next_sequence = 1u;
            table->streams[i].window_available = 1024u * 1024u;
            table->streams[i].open = 1u;
            return CWP_OK;
        }
    }

    return CWP_ERR_STREAM_LIMIT_EXCEEDED;
}

int cwp_stream_close(struct cwp_stream_table *table, uint32_t stream_id)
{
    struct cwp_stream *stream = cwp_stream_find(table, stream_id);

    if (stream == CWP_NULL) {
        return CWP_ERR_STREAM_NOT_FOUND;
    }

    if (stream_id == CWP_CONTROL_STREAM_ID) {
        return CWP_ERR_PROTOCOL;
    }

    stream->open = 0u;
    return CWP_OK;
}

struct cwp_stream *cwp_stream_find(struct cwp_stream_table *table, uint32_t stream_id)
{
    if (table == CWP_NULL) {
        return CWP_NULL;
    }

    for (uint32_t i = 0u; i < CWP_MAX_STREAMS; i++) {
        if (table->streams[i].open && table->streams[i].stream_id == stream_id) {
            return &table->streams[i];
        }
    }

    return CWP_NULL;
}

int cwp_stream_next_sequence(struct cwp_stream_table *table, uint32_t stream_id, uint32_t *sequence)
{
    struct cwp_stream *stream = cwp_stream_find(table, stream_id);

    if (sequence == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (stream == CWP_NULL) {
        return CWP_ERR_STREAM_NOT_FOUND;
    }

    *sequence = stream->next_sequence;
    stream->next_sequence++;

    return CWP_OK;
}
