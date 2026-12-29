# Minimal Go web app example
FROM golang:1.22-alpine AS builder

WORKDIR /app
COPY go.mod go.sum ./
COPY src/ .
RUN go build -o server .

FROM alpine:3.19
WORKDIR /app
COPY --from=builder /app/server .
EXPOSE 8080
EXPOSE 9090
CMD ["./server"]

FROM golang:1.22-bookworm AS devcontainer

ARG UID=1000
ARG GID=1000
RUN groupadd -g ${GID} devuser \
    && useradd -m -u ${UID} -g ${GID} -s /bin/bash devuser \
    && apt-get update \
    && apt-get install -y --no-install-recommends git openssh-client \
    && rm -rf /var/lib/apt/lists/*
USER devuser
