# ClamAV TLS Docker

[![Build and Push Docker Image](https://github.com/shopping2go/clamav-tls-docker/actions/workflows/build-and-publish.yml/badge.svg)](https://github.com/shopping2go/clamav-tls-docker/actions/workflows/build-and-publish.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Docker](https://img.shields.io/badge/Docker-Container-2496ED?logo=docker&logoColor=white)](https://github.com/shopping2go/clamav-tls-docker/pkgs/container/clamav-tls-docker)

`clamav-tls-docker` adds an stunnel TLS front end to the official `clamav/clamav`
image. Plain ClamD remains bound to `127.0.0.1`; only the TLS listener is
available inside the container network.

> [!WARNING]
> **Use at your own risk.** This project is provided as-is, without warranty,
> support, security guarantee, or fitness for any particular purpose. The
> authors and contributors are not responsible for malware escapes, false
> positives or negatives, data loss, service outages, certificate or network
> misconfiguration, or any direct or indirect damage resulting from use,
> modification, deployment, or distribution.
>
> A container is not a substitute for system hardening, backup and recovery
> processes, certificate lifecycle management, malware monitoring, or independent
> security review. Always test the image and configuration in a suitable
> environment before production use.

| Service | Default listener |
| --- | --- |
| ClamD | `127.0.0.1:3310` |
| stunnel | `0.0.0.0:3311` |
| Host | No published port |

The official `/init` entrypoint is preserved as `/init-clamav`. The project
wrapper validates certificates, locks ClamD to loopback, starts stunnel, and
then delegates startup to the original entrypoint. FreshClam and the official
ClamD/FreshClam environment variables therefore continue to work.

## Host layout

```text
/opt/clamav-tls/
|-- data/db/
|-- config/clamav/
|-- certs/
|   |-- ca.crt
|   |-- server.crt
|   `-- server.key
`-- logs/
```

Create the directories and set restrictive key permissions:

```bash
sudo install -d -o 100 -g 100 -m 0750 \
  /opt/clamav-tls/data/db \
  /opt/clamav-tls/config/clamav \
  /opt/clamav-tls/logs
sudo install -d -m 0755 /opt/clamav-tls/certs
```

The database directory is mounted at `/var/lib/clamav`. The official entrypoint
changes ownership as needed.

## Certificates

This deployment uses mutual TLS by default. Clients and the stunnel server must
both trust `ca.crt`; clients require the matching server certificate and private
key is not required for ordinary client trust. The server requires a client
certificate signed by `ca.crt`.

For a local test CA and server/client certificate:

```bash
./scripts/generate-test-certs.sh /opt/clamav-tls/certs
sudo chown 100:100 /opt/clamav-tls/certs/server.key
sudo chmod 0640 /opt/clamav-tls/certs/server.key
```

The private key must be readable by the container's `clamav` user (UID 100).
The container does not run stunnel as root to bypass host file permissions; it
checks key access and requires stunnel to start successfully before starting
ClamAV.

Never put private keys in the image or Git repository. Replace
`server.crt`, `server.key`, and `ca.crt`, then recreate or restart the
container.

Production certificate rotation does not require rebuilding the image:

```bash
docker compose up -d --force-recreate clamav-tls
```

## Docker Compose

Copy the example environment and start the stack:

```bash
cp .env.example .env
docker compose up -d --build
docker compose logs -f clamav-tls
```

Compose intentionally has no `ports:` entries. Attach the other application to
the `clamav-tls` network and connect to `clamav-tls:3311`.

For Portainer, deploy this repository as a Stack, set the bind paths on the host
Linux node, and provide the three certificate files plus the environment values.

## Port 3310 compatibility mode

Set `STUNNEL_TLS_PORT=3310` when another application expects TLS on port 3310.
The wrapper then changes ClamD to loopback port `3311` automatically:

```text
application -> container TLS:3310 -> stunnel -> ClamD 127.0.0.1:3311
```

To set both explicitly:

```dotenv
STUNNEL_TLS_PORT=3310
CLAMD_TCP_PORT=3311
```

No host port is published in either mode.

## Image versions

The build argument defaults to `clamav/clamav:stable` for local convenience.
For reproducible and production builds, pass an immutable image reference:

```bash
docker build --build-arg CLAMAV_IMAGE=clamav/clamav:stable -t clamav-tls:local .
# Docker build examples for pinned supported tags:
docker build --build-arg CLAMAV_IMAGE=clamav/clamav:1.5 -t clamav-tls:1.5 .
docker build --build-arg CLAMAV_IMAGE=clamav/clamav:1.5.1 -t clamav-tls:1.5.1 .
```

The scheduled GitHub Actions update check compares the stable manifest digest.
When it changes, it updates `.clamav-stable-digest` and opens a pull request.
Merged changes trigger a release build pinned to that manifest-list digest.
Release platforms are derived from the official image's manifest list, so the
published image only advertises architectures that the selected ClamAV base
image actually provides.

## Registries

The build workflow publishes:

- `ghcr.io/shopping2go/clamav-tls-docker:latest`
- `ghcr.io/shopping2go/clamav-tls-docker:<git-sha>`
- Docker Hub `latest`
- Docker Hub date and upstream ClamAV version tags

Required secrets: `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`, and optionally
`GHCR_PAT`. The normal workflow also uses `GITHUB_TOKEN`.

## Security checks

```bash
docker compose build
docker compose up -d
docker compose exec clamav-tls sh -c \
  'grep -E "^(TCPAddr|TCPSocket)" /etc/clamav/clamd.conf'
docker compose exec clamav-tls sh -c \
  'awk '\''NR>0 && $2 ~ /0CE6|0CF3/ {print}'\'' /proc/net/tcp'
docker compose exec clamav-tls /opt/clamav-tls/bin/healthcheck.sh
```

The first result must be `TCPAddr 127.0.0.1`. Use `ss -ltnp` in an image with
the optional package if you need process-attributed listener output.

The configuration requires TLS 1.2 or newer. Stunnel verifies client
certificates against `ca.crt` and does not offer a switch to disable verification.

## License

The project code is licensed under the [MIT License](LICENSE).

This project wraps and packages components with their own licenses:

- [ClamAV](https://github.com/Cisco-Talos/clamav) - GPL-2.0-or-later
- [stunnel](https://www.stunnel.org/) - GPL-2.0-or-later under package licensing
- [Alpine Linux](https://alpinelinux.org/) and Alpine packages - respective upstream licenses

Using or redistributing this project does not relicense any third-party
component. Review the upstream source, package license texts, and current
security advisories before distribution or production use. Third-party notices
and upstream references are collected in [NOTICE.md](NOTICE.md).

## Disclaimer

> **This project is provided "as is", without warranty of any kind.** The
> authors and contributors accept no liability for any damage, data loss,
> security incident, service interruption, malware detection failure,
> compliance issue, or other loss arising from the use or inability to use
> this software. **Use entirely at your own risk.** The full project license
> terms are available in [LICENSE](LICENSE).
