FROM --platform=$BUILDPLATFORM alpine:3.20 AS builder
RUN apk add --no-cache ca-certificates curl
RUN curl -fsSL -o /cloudflared https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm && \
    chmod 0755 /cloudflared

FROM scratch
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=builder --chmod=0755 /cloudflared /usr/local/bin/cloudflared
ENTRYPOINT ["/usr/local/bin/cloudflared"]
CMD ["tunnel", "--no-autoupdate", "run"]
