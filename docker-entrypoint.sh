#!/bin/sh
set -eu

CLAMD_TCP_PORT="${CLAMD_TCP_PORT:-3310}"
STUNNEL_TLS_PORT="${STUNNEL_TLS_PORT:-3311}"

if [ "$STUNNEL_TLS_PORT" = "3310" ] && [ "$CLAMD_TCP_PORT" = "3310" ]; then
    CLAMD_TCP_PORT="3311"
fi

cert="/opt/clamav-tls/certs/server.crt"
key="/opt/clamav-tls/certs/server.key"
ca="/opt/clamav-tls/certs/ca.crt"

if [ ! -r "$cert" ] || [ ! -r "$key" ] || [ ! -r "$ca" ]; then
    echo "ERROR: mount server.crt, server.key and ca.crt under /opt/clamav-tls/certs" >&2
    exit 1
fi

openssl x509 -in "$cert" -noout -checkend 0 >/dev/null
openssl x509 -in "$ca" -noout -checkend 0 >/dev/null
openssl pkey -in "$key" -check -noout >/dev/null
openssl verify -CAfile "$ca" "$cert" >/dev/null
if ! su-exec clamav test -r "$key"; then
    echo "ERROR: clamav user cannot read $key; set owner to UID 100 and mode to 0640" >&2
    exit 1
fi

cert_fp=$(openssl x509 -in "$cert" -noout -pubkey | openssl pkey -pubin -outform pem | sha256sum | awk '{print $1}')
key_fp=$(openssl pkey -in "$key" -pubout -outform pem | sha256sum | awk '{print $1}')
if [ "$cert_fp" != "$key_fp" ]; then
    echo "ERROR: server.crt and server.key do not match" >&2
    exit 1
fi

for config in clamd.conf freshclam.conf; do
    if [ ! -s "/etc/clamav/$config" ]; then
        cp "/opt/clamav-tls/defaults/$config" "/etc/clamav/$config"
        chown clamav:clamav "/etc/clamav/$config"
    fi
done

sed -i \
    -e '/^[[:space:]#]*TCPAddr[[:space:]]/d' \
    -e '/^[[:space:]#]*TCPSocket[[:space:]]/d' \
    /etc/clamav/clamd.conf
printf '\nTCPAddr 127.0.0.1\nTCPSocket %s\n' "$CLAMD_TCP_PORT" >> /etc/clamav/clamd.conf

sed -e "s|{{TLS_PORT}}|$STUNNEL_TLS_PORT|g" \
    -e "s|{{CLAMD_PORT}}|$CLAMD_TCP_PORT|g" \
    -e "s|{{CERT}}|$cert|g" \
    -e "s|{{KEY}}|$key|g" \
    -e "s|{{CA}}|$ca|g" \
    /opt/clamav-tls/stunnel.conf.template > /tmp/stunnel.conf

install -d -m 0755 -o clamav -g clamav /run/clamav
echo "Starting stunnel TLS $STUNNEL_TLS_PORT -> loopback ClamD $CLAMD_TCP_PORT"
su-exec clamav stunnel /tmp/stunnel.conf &
stunnel_pid=$!
sleep 1
if ! kill -0 "$stunnel_pid" 2>/dev/null; then
    wait "$stunnel_pid" || true
    echo "ERROR: stunnel failed to start; refusing to run without the TLS proxy" >&2
    exit 1
fi

exec /init-clamav "$@"
