#!/bin/sh
set -eu

docker pull --quiet clamav/clamav:stable >/dev/null
digest=$(docker inspect --format '{{index .RepoDigests 0}}' clamav/clamav:stable)
digest=${digest##*@}

version=$(docker run --rm --entrypoint clamd clamav/clamav:stable --version |
  tr '\r\n' ' ' | awk '{for (i=1;i<=NF;i++) if ($i=="ClamAV") {print $(i+1); exit}}')

printf 'digest=%s\nversion=%s\n' "$digest" "$version"
