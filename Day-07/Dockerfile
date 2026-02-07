FROM python:3.12-slim-bookworm
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin app \
 && apt-get update && apt-get -y upgrade && rm -rf /var/lib/apt/lists/* \
 && find / -xdev -perm /6000 -type f -exec chmod a-s {} + 2>/dev/null || true
WORKDIR /app
COPY --chown=10001:10001 app.py .
USER 10001
EXPOSE 8080
LABEL org.opencontainers.image.source="https://github.com/acme/hardened-app" \
      org.opencontainers.image.licenses="MIT"
CMD ["python", "app.py"]
