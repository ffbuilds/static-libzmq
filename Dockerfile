# syntax=docker/dockerfile:1

# bump: libzmq /LIBZMQ_VERSION=([\d.]+)/ https://github.com/zeromq/libzmq.git|*
# bump: libzmq after ./hashupdate Dockerfile LIBZMQ $LATEST
# bump: libzmq link "NEWS" https://github.com/zeromq/libzmq/blob/master/NEWS
ARG LIBZMQ_VERSION=4.3.5
ARG LIBZMQ_URL="https://github.com/zeromq/libzmq/releases/download/v${LIBZMQ_VERSION}/zeromq-${LIBZMQ_VERSION}.tar.gz"
ARG LIBZMQ_SHA256=6653ef5910f17954861fe72332e68b03ca6e4d9c7160eb3a8de5a5a913bfab43

# Must be specified
ARG ALPINE_VERSION

FROM alpine:${ALPINE_VERSION} AS base

FROM base AS download
ARG LIBZMQ_URL
ARG LIBZMQ_SHA256
ARG WGET_OPTS="--retry-on-host-error --retry-on-http-error=429,500,502,503 -nv"
WORKDIR /tmp
RUN \
  apk add --no-cache --virtual download \
    coreutils wget tar && \
  wget $WGET_OPTS -O zmq.tar.gz "$LIBZMQ_URL" && \
  echo "$LIBZMQ_SHA256  zmq.tar.gz" | sha256sum --status -c - && \
  mkdir zmq && \
  tar xf zmq.tar.gz -C zmq --strip-components=1 && \
  rm zmq.tar.gz && \
  apk del download

FROM base AS build
COPY --from=download /tmp/zmq/ /tmp/zmq/
WORKDIR /tmp/zmq
RUN \
  apk add --no-cache --virtual build \
    build-base pkgconf && \
  grep -r -l sha1_init external/sha1* | xargs sed -i 's/sha1_init/zeromq_sha1_init/g' && \
  ./configure --disable-shared --enable-static && \
  make -j$(nproc) install && \
  pkg-config --exists --modversion --path libzmq && \
  ar -t /usr/local/lib/libzmq.a && \
  readelf -h /usr/local/lib/libzmq.a && \
  apk del build

FROM scratch
ARG LIBZMQ_VERSION
COPY --from=build /usr/local/lib/pkgconfig/libzmq.pc /usr/local/lib/pkgconfig/libzmq.pc
COPY --from=build /usr/local/lib/libzmq.a /usr/local/lib/libzmq.a
COPY --from=build /usr/local/include/zmq.h /usr/local/include/zmq.h
COPY --from=build /usr/local/include/zmq_utils.h /usr/local/include/zmq_utils.h
