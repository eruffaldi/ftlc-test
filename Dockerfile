# syntax=docker/dockerfile:1
FROM gcc:14-bookworm AS build

ARG FTLC_REV=9100b970363dee285913c3fffadda33a41986435
RUN useradd --create-home --uid 10001 builder \
    && mkdir /build \
    && chown builder:builder /build
USER builder
WORKDIR /build

# Fetching is separate from executing any code from the repository.
RUN git init source \
    && git -C source remote add origin https://github.com/rysana-os/ftlc.git \
    && git -C source fetch --depth 1 origin "$FTLC_REV" \
    && git -C source checkout --detach FETCH_HEAD \
    && test "$(git -C source rev-parse HEAD)" = "$FTLC_REV"

WORKDIR /build/source
SHELL ["/bin/bash", "-c"]
RUN --network=none \
    mkdir -p build/gen \
    && g++ -std=c++23 -O0 -w src/tools/mkembed.cpp -o build/mkembed \
    && build/mkembed src build/gen \
    && g++ -std=c++23 -O0 -w -Isrc -Ibuild/gen src/tools/mkimage.cpp -o build/mkimage \
    && build/mkimage build/gen/libimage.bin build/gen/libimage_embed.cpp \
    && g++ -std=c++23 -O0 -w -Isrc -Ibuild/gen src/unity.cpp -static -o build/stage0 \
    && build/stage0 -std=c++23 -O3 -Wall -Wextra -Wno-unused-parameter \
        -Isrc -Ibuild/gen src/unity.cpp -static -o build/stage1 \
    && build/stage1 -std=c++23 -O3 -Wall -Wextra -Wno-unused-parameter \
        -Isrc -Ibuild/gen src/unity.cpp -static -o build/stage2
RUN --network=none \
    TIMEFORMAT='Last FTLC recompilation: real %3R s, user %3U s, sys %3S s' \
    && { time build/stage2 -std=c++23 -O3 -Wall -Wextra -Wno-unused-parameter \
        -Isrc -Ibuild/gen src/unity.cpp -static -o build/stage3; } \
    && cmp build/stage2 build/stage3

FROM debian:bookworm-slim
RUN useradd --create-home --uid 10001 ftlc \
    && mkdir /work \
    && chown ftlc:ftlc /work
COPY --from=build /build/source/build/stage2 /usr/local/bin/ftlc
COPY --from=build /build/source/LICENSE /usr/share/doc/ftlc/copyright
USER ftlc
WORKDIR /work
ENTRYPOINT ["ftlc"]
