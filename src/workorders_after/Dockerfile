# The recipe for the *after* app of demo 9, built like the API of demo 2:
#   docker build -t workorders-after:0.1.0 src/workorders_after
ARG PYTHON_VERSION=3.13
FROM python:${PYTHON_VERSION}-slim

# An unprivileged user, and the one folder it may write to: the volume is mounted there.
ARG APP_UID=10001
RUN useradd --uid ${APP_UID} --no-create-home --shell /usr/sbin/nologin app \
    && install --directory --owner=app --group=app /data

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

WORKDIR /app
COPY . workorders_after/

# No setting is baked in: PORT, SITE_NAME and DATABASE_PATH are given when it starts.
USER app
EXPOSE 8080
CMD ["python", "-m", "workorders_after"]
