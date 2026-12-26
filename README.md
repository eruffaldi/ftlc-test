# Motivation

This project tests the recently published FTLC compiler. 

This project uses a container version of the compilation and speed test.

Build the image:

```sh
docker build -t ftlc:local .
```

The Dockerfile pins FTLC to commit `9100b970363dee285913c3fffadda33a41986435`, update
it to take more recent versions

It bootstraps the compiler with GCC 14, then uses FTLC to build itself twice.
The build checks that the two self-hosted results are identical and installs
the first of them. Unlike the upstream release build, it does not include
the trained runtime cache, so it is not the upstream release binary.
The build log reports wall-clock, user CPU and system CPU time for the final
self-compilation; a cached Docker build reuses the previous result.
Source retrieval requires network access; all compilation and execution of
FTLC's build tools occurs as an unprivileged user with networking disabled.

Run the compiler without host mounts or network access:

```sh
docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges \
  --read-only --tmpfs /tmp --tmpfs /work:mode=1777 ftlc:local --version
```

For a disposable compile-and-run test:

```sh
docker run --rm -i --network none --cap-drop ALL \
  --security-opt no-new-privileges --read-only --tmpfs /tmp --tmpfs /work:exec,mode=1777 \
  --entrypoint sh ftlc:local -c \
  'cat > /work/hello.c && ftlc /work/hello.c -o /work/hello && /work/hello' <<'EOF'
#include <stdio.h>
int main(void) { puts("Hello from FTLC"); return 0; }
EOF
```

The image runs as UID
10001, so any deliberately mounted output directory must be writable by that
UID.

# Practical Use

Run the compiler against the current directory:

```sh
/path/to/ftlc.docker hello.c -o hello
```

Or select another source directory using the environment:

```sh
FTLC_SOURCE_DIR=/path/to/sources /path/to/ftlc.docker hello.c -o hello
```

Compiler arguments are relative to the selected directory, which is mounted
read-write at `/work`. The container runs with the invoking user's UID and
primary GID, so outputs have the same ownership. Running the wrapper as root
also runs the container process as root. The mounted directory and everything
accessible through it can be read or changed by the compiler; use a disposable
directory without sensitive files. Paths containing commas are not supported.
Containers share the host kernel, so use a disposable VM for stronger isolation.

Check the updated limitations and differences, that are really strong! 

https://github.com/rysana-os/ftlc/blob/master/docs/differences.md

