# The headless IridiumAO server (docs/SERVER.md section 11). Written, not built
# here: building downloads Godot, which is the owner's call. To build:
#
#   docker build -t argentao-server --build-arg GODOT_SHA512=<sha512 of the zip> .
#   docker run -d --name argentao -p 127.0.0.1:7777:7777 -v argentao-data:/data argentao-server
#
# 7777 is the game's WebSocket (plain ws://). Publish it on 127.0.0.1 and put a
# reverse proxy (Caddy) in front for wss:// (SV8). The admin channel is on
# 127.0.0.1:7778 *inside* the container only:
#   docker exec argentao /app/tools/server_admin.sh who
# `docker stop` sends SIGTERM; the launcher turns it into a clean stop (everyone
# saved, the world written), so give it time: `docker stop -t 60`.

FROM debian:bookworm-slim

ARG GODOT_VERSION=4.7.2-stable
# The checksum of the zip (from the release's SHA512-SUMS.txt); the build
# stops if it does not match. Required: there is no default.
ARG GODOT_SHA512

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl unzip \
 && rm -rf /var/lib/apt/lists/* \
 && test -n "$GODOT_SHA512" \
 && curl -fsSL -o /tmp/godot.zip "https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" \
 && echo "${GODOT_SHA512}  /tmp/godot.zip" | sha512sum -c - \
 && unzip -q /tmp/godot.zip -d /tmp/godot \
 && mv /tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64 /usr/local/bin/godot \
 && rm -rf /tmp/godot /tmp/godot.zip \
 && useradd --create-home --uid 10001 argentao

WORKDIR /app
# Only what the server reads: the rules, the server, the game's tables and maps.
COPY project.godot /app/project.godot
COPY sim /app/sim
COPY server /app/server
COPY content /app/content
COPY maps /app/maps
COPY tools/server_run.sh tools/server_admin.sh /app/tools/
RUN chown -R argentao /app && mkdir /data && chown argentao /data

USER argentao
# Imports the scripts once, so the first start does not.
RUN godot --headless --path /app --import || true

VOLUME /data
EXPOSE 7777
ENV ARGENTAO_DATA=/data
ENTRYPOINT ["/app/tools/server_run.sh", "--data", "/data", "--address", "0.0.0.0", "--port", "7777", "--admin-port", "7778"]
