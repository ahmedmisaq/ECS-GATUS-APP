# Stage 1 - Build Caddy
FROM golang:alpine AS builder

RUN addgroup -S -g 10001 caddy && \
    adduser -S -D -H -u 10001 -G caddy ahmedisaq

RUN apk add --no-cache ca-certificates

WORKDIR /app

COPY caddy-master/ .

RUN go mod tidy -diff

RUN CGO_ENABLED=0 GOOS=linux go build -o /app/caddy ./cmd/caddy

# Prepare runtime directories
RUN mkdir -p /config /data


# Stage 2 - Minimal runtime image
FROM scratch

# Copy user and group information
COPY --from=builder /etc/passwd /etc/passwd
COPY --from=builder /etc/group /etc/group

# Copy Caddy binary and configuration
COPY --from=builder /app/caddy /caddy
COPY Caddyfile /etc/caddy/Caddyfile

# Copy CA certificates
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt

# Copy writable runtime directories
COPY --from=builder --chown=10001:10001 /config /config
COPY --from=builder --chown=10001:10001 /data /data

# Configure runtime environment
ENV XDG_CONFIG_HOME=/config
ENV XDG_DATA_HOME=/data

EXPOSE 8080

# Run as non-root
USER 10001:10001

ENTRYPOINT ["/caddy"]
CMD ["run", "--config", "/etc/caddy/Caddyfile", "--adapter", "caddyfile"]