# PCRCalculator server-linux is a self-contained .NET 8, linux-x64 app.
# runtime-deps provides the native OS libraries only; no .NET SDK is needed to build.
# The published binary is x86-64 only; select its base image even on ARM build hosts.
# hadolint ignore=DL3029
FROM --platform=linux/amd64 mcr.microsoft.com/dotnet/runtime-deps:8.0.34-bookworm-slim@sha256:54c5e25d41d6df433e520750bacfa4eed1f664140cd36b37c189dd6c6df33d79

ENV PCRCALC_PERSISTENT_DATA_PATH=/data \
    HOME=/home/app \
    DOTNET_EnableDiagnostics=0

WORKDIR /app

# Build context directory that contains the extracted upstream publish/ contents.
# CI downloads and verifies the upstream release into this directory before building.
ARG PCR_PACKAGE_DIR=stage/publish

# Keep the published layout: the server expects ./Data and ./Models beside the executable.
COPY ${PCR_PACKAGE_DIR}/ ./
COPY licenses/PCRCalculator-LICENSE.txt /usr/share/doc/pcrcalculator/LICENSE

# Extracted Windows files may lack the execute bit. /data is the app's writable cache directory.
RUN chmod 0755 /app/PCRCalculatorServer \
    && mkdir -p /data \
    && chown app:app /data

# The upstream Linux package does not bundle SQLite. Provide the Debian runtime
# library under the unversioned name expected by Mono.Data.Sqlite's P/Invoke.
# hadolint ignore=DL3008
RUN apt-get update \
    && apt-get install -y --no-install-recommends libsqlite3-0 \
    && ln -s /usr/lib/x86_64-linux-gnu/libsqlite3.so.0 /app/libsqlite3.so \
    && rm -rf /var/lib/apt/lists/*

# The upstream server writes 存档.json beside the executable in /app.
# Running as root keeps that upstream save path writable.
# hadolint ignore=DL3002
USER 0:0
EXPOSE 8080
VOLUME ["/data"]

# The server has no health endpoint, so only check that it is accepting TCP connections.
HEALTHCHECK --interval=30s --timeout=5s --start-period=300s --retries=5 \
  CMD ["timeout", "3", "bash", "-c", "exec 3<>/dev/tcp/127.0.0.1/8080"]

ENTRYPOINT ["/app/PCRCalculatorServer"]
CMD ["--server", "--host", "0.0.0.0", "--port", "8080"]
