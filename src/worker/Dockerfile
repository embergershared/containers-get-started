# The recipe for the worker image. Build it from this folder:
#   docker build -t readings-worker:0.1.0 src/worker
# Same steps as the API's Dockerfile; the difference is the start command:
# this container runs once and exits with a code, it does not listen on a port.

ARG PYTHON_VERSION=3.13
FROM python:${PYTHON_VERSION}-slim

ARG APP_UID=10001
RUN useradd --uid ${APP_UID} --no-create-home --shell /usr/sbin/nologin app

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

WORKDIR /app
COPY . worker/

USER app
CMD ["python", "-m", "worker"]
