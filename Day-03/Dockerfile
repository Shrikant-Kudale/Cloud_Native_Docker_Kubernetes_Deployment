# syntax=docker/dockerfile:1.7
# Final image: scratch + static Go binary (~6 MB)
FROM golang:1.23-bookworm AS builder
WORKDIR /src
COPY go.mod ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .
ARG TARGETOS=linux
ARG TARGETARCH=amd64
RUN --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
    go build -trimpath -ldflags="-s -w" -o /out/hello .

# Create non-root passwd entry to copy into scratch
RUN echo 'app:x:10001:10001::/:/sbin/nologin' > /out/passwd

FROM scratch
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=builder /usr/share/zoneinfo /usr/share/zoneinfo
COPY --from=builder /out/passwd /etc/passwd
COPY --from=builder /out/hello /hello
USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["/hello"]
