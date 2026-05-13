#include "handshake.h"

#include "../../include/cwp.h"

void cwp_handshake_init(struct cwp_handshake *handshake, uint64_t nonce)
{
    if (handshake == CWP_NULL) {
        return;
    }

    handshake->state = CWP_HANDSHAKE_STATE_INIT_SENT;
    handshake->nonce = nonce;
    handshake->session_id = 0u;
}

int cwp_handshake_mark_response(struct cwp_handshake *handshake)
{
    if (handshake == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (handshake->state != CWP_HANDSHAKE_STATE_INIT_SENT) {
        handshake->state = CWP_HANDSHAKE_STATE_FAILED;
        return CWP_ERR_PROTOCOL;
    }

    handshake->state = CWP_HANDSHAKE_STATE_RESPONSE_RECEIVED;
    return CWP_OK;
}

int cwp_handshake_complete(struct cwp_handshake *handshake, uint64_t session_id)
{
    if (handshake == CWP_NULL) {
        return CWP_ERR_INTERNAL;
    }

    if (handshake->state != CWP_HANDSHAKE_STATE_RESPONSE_RECEIVED) {
        handshake->state = CWP_HANDSHAKE_STATE_FAILED;
        return CWP_ERR_PROTOCOL;
    }

    handshake->session_id = session_id;
    handshake->state = CWP_HANDSHAKE_STATE_ESTABLISHED;

    return CWP_OK;
}

void cwp_handshake_fail(struct cwp_handshake *handshake)
{
    if (handshake != CWP_NULL) {
        handshake->state = CWP_HANDSHAKE_STATE_FAILED;
    }
}
