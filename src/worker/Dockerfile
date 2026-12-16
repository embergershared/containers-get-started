# The recipe for the worker image. Build it from this folder:
#   docker build -t readings-worker:0.1.0 src/worker
# Same steps as the API's Dockerfile; the difference is the start command:
# this container runs once and exits with a code, it does not listen on a port.

ARG PYTHON_VERSION=3.13
FROM python:${PYTHON_VERSION}-slim

# Debian security fixes, as of this date (see the API's Dockerfile, step 2).
ARG DEBIAN_SNAPSHOT=20261208T180000Z
RUN . /etc/os-release \
    && echo "deb [check-valid-until=no signed-by=/usr/share/keyrings/debian-archive-keyring.pgp] http://snapshot.debian.org/archive/debian-security/${DEBIAN_SNAPSHOT} ${VERSION_CODENAME}-security main" > /tmp/fixes.list \
    && apt-get -o Dir::Etc::sourcelist=/tmp/fixes.list -o Dir::Etc::sourceparts=- update --error-on=any \
    && apt-get -o Dir::Etc::sourcelist=/tmp/fixes.list -o Dir::Etc::sourceparts=- upgrade --yes \
    && rm -rf /tmp/fixes.list /var/lib/apt/lists/*

# An unprivileged user, then the tools that manage users are removed (the API's step 3).
ARG APP_UID=10001
RUN useradd --uid ${APP_UID} --no-create-home --shell /usr/sbin/nologin app \
    && apt-get purge --yes --allow-remove-essential passwd login login.defs adduser \
    && apt-get autoremove --purge --yes

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

RUN python -m pip uninstall --yes --root-user-action=ignore pip

WORKDIR /app
COPY . worker/

ARG APP_VERSION=dev
ARG GIT_COMMIT=unknown
LABEL org.opencontainers.image.version=${APP_VERSION} \
      org.opencontainers.image.revision=${GIT_COMMIT}

USER app
CMD ["python", "-m", "worker"]
