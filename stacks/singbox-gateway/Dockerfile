# Build sing-box-lx (Leadaxe fork) from source: stock sing-box + xhttp + AmneziaWG 2.0.
# The fork ships no image, so we compile a pinned tag ourselves (see ADR-0007).
# Update = bump LX_TAG and rebuild:  docker compose build --no-cache
# Keep LX_TAG in sync with compose.yaml (single upgrade point for the gateway core).
ARG LX_TAG=v1.14.0-lx.15

FROM golang:1.24-alpine AS build
ARG LX_TAG
RUN apk add --no-cache git build-base
WORKDIR /src
RUN git clone --depth 1 --branch "${LX_TAG}" --recurse-submodules \
      https://github.com/Leadaxe/sing-box-lx.git .
# with_xhttp + with_awg are the fork's transports; with_wireguard is the base for AmneziaWG
# endpoints; the rest are the standard client tags (gvisor TUN stack, QUIC for Hy2/TUIC, uTLS
# for Reality fingerprints, clash api for later UI).
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" \
      -tags "with_gvisor,with_quic,with_utls,with_clash_api,with_wireguard,with_xhttp,with_awg" \
      -o /out/sing-box ./cmd/sing-box \
  && /out/sing-box version

FROM alpine:3.20
# ca-certificates: TLS to the exit; wget (busybox) is used by the compose healthcheck.
RUN apk add --no-cache ca-certificates && mkdir -p /etc/sing-box
COPY --from=build /out/sing-box /usr/local/bin/sing-box
ENTRYPOINT ["sing-box"]
CMD ["run", "-c", "/etc/sing-box/config.json"]
