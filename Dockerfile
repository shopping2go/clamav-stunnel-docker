ARG CLAMAV_IMAGE=clamav/clamav:stable

FROM ${CLAMAV_IMAGE}

LABEL org.opencontainers.image.title="clamav-tls" \
      org.opencontainers.image.description="Official ClamAV image with a TLS stunnel front end" \
      org.opencontainers.image.source="https://github.com/shopping2go/clamav-tls-docker" \
      org.opencontainers.image.url="https://github.com/shopping2go/clamav-tls-docker" \
      org.opencontainers.image.licenses="MIT AND GPL-2.0-or-later"

RUN apk add --no-cache stunnel openssl su-exec netcat-openbsd \
    && cp /init /init-clamav \
    && install -d -m 0755 /opt/clamav-tls/defaults /opt/clamav-tls/bin \
    && cp /etc/clamav/clamd.conf /opt/clamav-tls/defaults/clamd.conf \
    && cp /etc/clamav/freshclam.conf /opt/clamav-tls/defaults/freshclam.conf

COPY docker-entrypoint.sh /opt/clamav-tls/bin/docker-entrypoint.sh
COPY healthcheck.sh /opt/clamav-tls/bin/healthcheck.sh
COPY stunnel.conf.template /opt/clamav-tls/stunnel.conf.template

RUN chmod 0755 /opt/clamav-tls/bin/docker-entrypoint.sh /opt/clamav-tls/bin/healthcheck.sh \
    /init-clamav

EXPOSE 3311

HEALTHCHECK --interval=30s --timeout=10s --start-period=6m --retries=3 \
    CMD /opt/clamav-tls/bin/healthcheck.sh

ENTRYPOINT ["/opt/clamav-tls/bin/docker-entrypoint.sh"]
