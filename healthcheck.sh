#!/bin/sh
set -eu

CLAMD_TCP_PORT="${CLAMD_TCP_PORT:-3310}"
STUNNEL_TLS_PORT="${STUNNEL_TLS_PORT:-3311}"

if [ "$STUNNEL_TLS_PORT" = "3310" ] && [ "$CLAMD_TCP_PORT" = "3310" ]; then
    CLAMD_TCP_PORT="3311"
fi

if [ "${CLAMAV_NO_CLAMD:-false}" != "true" ]; then
    [ "$(printf 'PING\n' | nc -w 2 127.0.0.1 "$CLAMD_TCP_PORT")" = "PONG" ]
fi

printf 'PING\n' | openssl s_client \
    -quiet \
    -connect "127.0.0.1:$STUNNEL_TLS_PORT" \
    -CAfile /opt/clamav-tls/certs/ca.crt \
    -cert /opt/clamav-tls/certs/server.crt \
    -key /opt/clamav-tls/certs/server.key \
    -verify_return_error \
    -servername localhost >/tmp/clamav-tls-health.out 2>/tmp/clamav-tls-health.err

grep -q 'PONG' /tmp/clamav-tls-health.out
