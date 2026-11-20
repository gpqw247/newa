FROM python:3.12-slim

# ── Why this file changed ────────────────────────────────────────────────
# The old CMD was:  uvicorn api_test:app --host 0.0.0.0 --port $PORT
# If the panel did not inject PORT, that became `--port` with no value,
# uvicorn exited immediately ("expected one argument") and the reverse
# proxy in front of the container answered 502 Bad Gateway — which is
# exactly what https://...nip.swatantra.cloud was returning on every path,
# including /health.
#
# Now the port is resolved defensively (PORT -> SERVER_PORT -> APP_PORT ->
# 8000), the value is printed on boot so the panel log shows it, and the
# container only ever binds 0.0.0.0 (never 127.0.0.1).
# ────────────────────────────────────────────────────────────────────────
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PORT=8000

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=25s --retries=3 \
    CMD python -c "import os,urllib.request;urllib.request.urlopen('http://127.0.0.1:'+os.environ.get('PORT','8000')+'/health', timeout=4).read()" || exit 1

CMD ["sh", "-c", "PORT=\"${PORT:-${SERVER_PORT:-${APP_PORT:-8000}}}\"; echo \"[boot] binding 0.0.0.0:$PORT  (PORT=${PORT:-unset})\"; exec uvicorn api_test:app --host 0.0.0.0 --port \"$PORT\" --proxy-headers --forwarded-allow-ips='*'"]
