#!/bin/sh
set -eu

out="${1:-./certs}"
mkdir -p "$out"
chmod 0755 "$out"

openssl req -x509 -newkey rsa:4096 -nodes -sha256 -days 3650 \
  -subj "/CN=ClamAV TLS Test CA" \
  -keyout "$out/ca.key" -out "$out/ca.crt" >/dev/null 2>&1

openssl req -newkey rsa:2048 -nodes -sha256 \
  -subj "/CN=localhost" \
  -keyout "$out/server.key" -out "$out/server.csr" >/dev/null 2>&1

cat > "$out/server.ext" <<'EOF'
subjectAltName=DNS:localhost,IP:127.0.0.1
keyUsage=digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth,clientAuth
EOF

openssl x509 -req -sha256 -days 3650 \
  -in "$out/server.csr" \
  -CA "$out/ca.crt" -CAkey "$out/ca.key" -CAcreateserial \
  -extfile "$out/server.ext" -out "$out/server.crt" >/dev/null 2>&1

rm -f "$out/server.csr" "$out/server.ext" "$out/ca.srl"
chmod 0644 "$out/ca.crt" "$out/server.crt"
chmod 0640 "$out/server.key"
rm -f "$out/ca.key"

echo "Test certificates written to $out"
