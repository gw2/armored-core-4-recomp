FROM python:3.13-slim
RUN useradd --system --create-home --uid 10001 ac4 && mkdir /data && chown ac4 /data
WORKDIR /app
COPY ac4_server.py .
USER ac4
ENV AC4_DB=/data/leaderboard.db AC4_PORT=8080 PYTHONUNBUFFERED=1
VOLUME /data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD python -c "import urllib.request,os;urllib.request.urlopen('http://127.0.0.1:%s/v1/health'%os.environ['AC4_PORT'],timeout=2)"
CMD ["python", "-I", "ac4_server.py"]
