#!/usr/bin/env bash
# Tests the two images as containers: the API answers with the version it was built as, the
# worker reads it and exits with 0, and the API stops when asked to.
#   scripts/test-images.sh <tag>
set -euo pipefail

tag="${1:?usage: test-images.sh <tag>}"
network="readings-test-$$"
api="readings-api-test-$$"
ready_attempts=30

cleanup() {
  docker rm --force "$api" >/dev/null 2>&1 || true
  docker network rm "$network" >/dev/null 2>&1 || true
}
trap cleanup EXIT

# Asks the API from inside its own container: nothing is published on the host.
ask() {
  docker exec "$api" python -c \
    "import sys, urllib.request; print(urllib.request.urlopen('http://localhost:8080' + sys.argv[1], timeout=3).read().decode())" "$1"
}

docker network create "$network" >/dev/null
docker run --detach --name "$api" --network "$network" "readings-api:$tag" >/dev/null

for ((attempt = 1; ; attempt++)); do
  if ask /readyz >/dev/null 2>&1; then break; fi
  if ((attempt == ready_attempts)); then
    echo "The API was not ready after $ready_attempts attempts. Its log:" >&2
    docker logs "$api" >&2
    exit 1
  fi
  sleep 1
done

answer=$(ask /)
echo "API: $answer"
if [[ "$answer" != *"\"version\": \"$tag\""* ]]; then
  echo "The API does not report version $tag." >&2
  exit 1
fi

user=$(docker exec "$api" id -un)
if [[ "$user" == root ]]; then
  echo "The API runs as root." >&2
  exit 1
fi

docker run --rm --network "$network" --env "API_URL=http://$api:8080" "readings-worker:$tag"

docker stop "$api" >/dev/null
exit_code=$(docker inspect --format '{{.State.ExitCode}}' "$api")
if [[ "$exit_code" != 0 ]]; then
  echo "The API did not stop cleanly: exit code $exit_code." >&2
  exit 1
fi
echo "Both images work: version $tag, user $user, clean stop."
