FROM alpine:3.23@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2 AS build

RUN apk add --no-cache build-base cargo
WORKDIR /build
COPY Cargo.toml Cargo.lock LICENSE_HEADER ./
COPY src/ ./src/
RUN cargo build --locked --release

FROM alpine:3.23@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2

RUN apk add --no-cache libgcc
COPY --from=build /build/target/release/rqotdd /rqotdd
COPY database.txt /
COPY LICENSE /usr/share/licenses/rqotdd/LICENSE

ARG IMAGE_SOURCE=https://github.com/baobao1270/rqotdd
ARG IMAGE_VERSION=1.0.1
ARG IMAGE_REVISION=unknown
LABEL org.opencontainers.image.source="${IMAGE_SOURCE}" \
      org.opencontainers.image.description="Rust Quote Of The Day (QotD) Daemon" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.version="${IMAGE_VERSION}" \
      org.opencontainers.image.revision="${IMAGE_REVISION}" \
      org.opencontainers.image.authors="Joseph Chris <me@josephcz.com>"

WORKDIR /
EXPOSE 17/tcp 17/udp 787/tcp
ENTRYPOINT ["/rqotdd"]
CMD ["--ssl-port", "0"]
