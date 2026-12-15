# The recipe for the API image. Build it from this folder:
#   docker build -t readings-api:0.1.0 --build-arg APP_VERSION=0.1.0 src/api

# 1. Start from a small, supported base image: Debian with Python, nothing else.
ARG PYTHON_VERSION=3.13
FROM python:${PYTHON_VERSION}-slim

# 2. Create an unprivileged user. This layer never changes, so it is built once and cached.
ARG APP_UID=10001
RUN useradd --uid ${APP_UID} --no-create-home --shell /usr/sbin/nologin app

# 3. Python settings for a container: logs appear at once, no cache files are written. Then
#    remove pip: the app installs nothing, and a tool that is not there needs no security fix.
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1
RUN python -m pip uninstall --yes --root-user-action=ignore pip

# 4. Copy the code last: it changes most often, so only this layer is rebuilt.
WORKDIR /app
COPY . api/

# 5. Stamp the image with its version (shown by GET /) and the commit it was built
#    from (a label, read with docker image inspect). Settings such as PORT and
#    SITE_NAME are not set here: they are given when the container starts.
ARG APP_VERSION=dev
ARG GIT_COMMIT=unknown
ENV APP_VERSION=${APP_VERSION}
LABEL org.opencontainers.image.version=${APP_VERSION} \
      org.opencontainers.image.revision=${GIT_COMMIT}

# 6. Run as the unprivileged user, document the port, and say how to start.
USER app
EXPOSE 8080
CMD ["python", "-m", "api"]
