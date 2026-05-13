#ifndef CWP_HANDSHAKE_H
#define CWP_HANDSHAKE_H

#include "../types.h"

enum cwp_handshake_state {
    CWP_HANDSHAKE_STATE_NEW = 0,
    CWP_HANDSHAKE_STATE_INIT_SENT = 1,
    CWP_HANDSHAKE_STATE_RESPONSE_RECEIVED = 2,
    CWP_HANDSHAKE_STATE_ESTABLISHED = 3,
    CWP_HANDSHAKE_STATE_FAILED = 4
};

struct cwp_handshake {
    enum cwp_handshake_state state;
    uint64_t nonce;
    uint64_t session_id;
};

void cwp_handshake_init(struct cwp_handshake *handshake, uint64_t nonce);
int cwp_handshake_mark_response(struct cwp_handshake *handshake);
int cwp_handshake_complete(struct cwp_handshake *handshake, uint64_t session_id);
void cwp_handshake_fail(struct cwp_handshake *handshake);

#endif
