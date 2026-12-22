# Stage 1 - Build backend
FROM golang:1.27-bookworm AS server-builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    libc6-dev \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g 10001 fider && useradd -m  -u 10001 ahmedisaq -g fider && \
    mkdir -p /server /go && \
    chown -R ahmedisaq:fider /server /go

WORKDIR /server

ENV HOME=/home/ahmedisaq
ENV GOPATH=/go
ENV GOCACHE=/home/ahmedisaq/.cache/go-build

USER ahmedisaq

COPY --chown=ahmedisaq:fider fider/go.mod fider/go.sum ./

RUN --mount=type=cache,id=fider-go-mod-nonroot,target=/go/pkg/mod,uid=10001,gid=10001 \
    go mod download

COPY --chown=ahmedisaq:fider fider/ ./

ARG COMMITHASH
ARG VERSION
ARG TARGETOS
ARG TARGETARCH

RUN --mount=type=cache,id=fider-go-mod-nonroot,target=/go/pkg/mod,uid=10001,gid=10001 \
    --mount=type=cache,id=fider-go-build-nonroot,target=/home/ahmedisaq/.cache/go-build,uid=10001,gid=10001 \
    COMMITHASH=${COMMITHASH} VERSION=${VERSION} \
    GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
    make build-server
    
    
# Stage 2 - Build Frontend 

FROM node:24-bookworm AS ui-builder 

WORKDIR /ui

RUN groupadd -g 10001 fider && useradd -m  -u 10001 ahmedisaq -g fider && \
    chown -R ahmedisaq:fider /ui 

ENV HOME=/home/ahmedisaq    

USER ahmedisaq

COPY --chown=ahmedisaq:10001 fider/package.json fider/package-lock.json ./

RUN --mount=type=cache,id=fider-frontend-nonroot,target=/home/ahmedisaq/.npm,uid=10001,gid=10001 \
    npm ci --maxsockets 1

COPY --chown=ahmedisaq:10001 fider/ .

RUN make build-ssr
RUN make build-ui


# Stage 3 - Production Build

FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y ca-certificates --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

RUN groupadd -g 10001 fider && useradd -m  -u 10001 ahmedisaq -g fider

ENV HOME=/home/ahmedisaq  

USER ahmedisaq

COPY --from=server-builder --chown=0:0 /server/migrations /app/migrations
COPY --from=server-builder --chown=0:0 /server/fider /app/fider
COPY --from=server-builder --chown=0:0 /server/views /app/views
COPY --from=server-builder --chown=0:0 /server/locale /app/locale
COPY --from=server-builder --chown=0:0 /server/static /app/static


COPY --from=ui-builder --chown=0:0 /ui/dist /app/dist
COPY --from=ui-builder --chown=0:0 /ui/ssr.js /app/ssr.js
COPY --from=ui-builder --chown=0:0 /ui/favicon.png /app/favicon.png
COPY --from=ui-builder --chown=0:0 /ui/robots.txt /app/robots.txt

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 CMD [ "./fider", "ping" ]

CMD [ "sh", "-c", "./fider migrate && exec ./fider" ]




