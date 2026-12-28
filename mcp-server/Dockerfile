# syntax=docker/dockerfile:1
FROM rust:1-bookworm AS build
WORKDIR /src
COPY Cargo.toml Cargo.lock ./
COPY src ./src
RUN cargo build --release --locked

FROM debian:bookworm-slim
RUN useradd --create-home --uid 10001 kalaartha \
    && mkdir -p /data \
    && chown kalaartha:kalaartha /data
COPY --from=build /src/target/release/kalaartha-mcp /usr/local/bin/kalaartha-mcp
USER kalaartha
ENV KALAARTHA_MCP_DATA_DIR=/data
ENV KALAARTHA_SYNC_DATA_DIR=/data-sync
# Port server sinkronisasi real-time (perintah sync-serve).
EXPOSE 8787
VOLUME ["/data"]
# MCP berjalan lewat stdio, bukan port jaringan. Jalankan dengan
# `docker run -i` atau docker compose agar client dapat berbicara
# lewat stdin/stdout container.
ENTRYPOINT ["/usr/local/bin/kalaartha-mcp"]
CMD ["serve"]
