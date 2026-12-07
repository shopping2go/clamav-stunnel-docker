#!/bin/sh
set -eu

inspect=$(docker buildx imagetools inspect clamav/clamav:stable)
digest=$(printf '%s\n' "$inspect" | awk '$1 == "Digest:" {print $2; exit}')
if ! printf '%s' "$digest" | grep -Eq '^sha256:[0-9a-f]{64}$'; then
  echo "Failed to resolve immutable multi-platform digest for clamav/clamav:stable" >&2
  exit 1
fi

docker pull --quiet "clamav/clamav@$digest" >/dev/null
version=$(docker run --rm --entrypoint clamd "clamav/clamav@$digest" --version |
  tr '\r\n' ' ' | awk '{for (i=1;i<=NF;i++) if ($i=="ClamAV") {split($(i+1), version, "/"); print version[1]; exit}}')

printf 'digest=%s\nversion=%s\n' "$digest" "$version"
