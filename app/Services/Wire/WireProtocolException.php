<?php

namespace App\Services\Wire;

use RuntimeException;

/**
 * Raised when a Coolify Wire Protocol (CWP) frame is malformed: bad magic,
 * unsupported version, payload that is too large, or a CRC32 mismatch.
 */
class WireProtocolException extends RuntimeException {}
