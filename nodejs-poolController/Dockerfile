FROM ghcr.io/tagyoureit/njspc:latest
USER root
COPY run.sh /run.sh
RUN chmod +x /run.sh
ENV PERSIST_DIRS="data backups web/bindings/custom"
ENTRYPOINT ["/run.sh","node","dist/app.js"]
