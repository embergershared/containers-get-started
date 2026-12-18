# The *before* app put in a container as it is, to see what goes wrong (demo 6). Not a model:
# it runs as root, its settings are baked in, and its logs and data die with the container.
#   docker build -t workorders-before:0.1.0 src/workorders_before
ARG PYTHON_VERSION=3.13
FROM python:${PYTHON_VERSION}-slim
WORKDIR /app
COPY . workorders_before/
EXPOSE 8081
CMD ["python", "-m", "workorders_before"]
