#!/usr/bin/env bash
# The deployment steps of .github/workflows/containers.yml, in the order it runs them:
#   push      the tested images (images/*.tar) go to the registry, once per tag
#   stage     a new revision of the API, without traffic, is deployed and tested
#   promote   that revision gets the traffic, and the jobs get the same tag
# Needs an Azure CLI that is signed in, and these environment variables:
#   TAG, REGISTRY, RESOURCE_GROUP, APP, and for promote MANUAL_JOB and SCHEDULED_JOB
# Logs are public: no command prints a resource.
set -euo pipefail

: "${TAG:?}" "${REGISTRY:?}" "${RESOURCE_GROUP:?}" "${APP:?}"
server="$REGISTRY.azurecr.io"
label="next"
suffix="c$TAG"
revision="$APP--$suffix"
on_app=(--name "$APP" --resource-group "$RESOURCE_GROUP")
answer_attempts=30
answer_wait_seconds=5

az config set extension.use_dynamic_install=yes_without_prompt --only-show-errors

# Puts the names of the revisions that match a JMESPath filter in the array "found". Reading
# the output first makes a failed call stop the script, instead of looking like "none".
find_revisions() {
  local names
  names=$(az containerapp revision list "${on_app[@]}" --all --only-show-errors \
    --query "[?$1].name" --output tsv)
  found=()
  if [[ -n "$names" ]]; then mapfile -t found <<<"$names"; fi
}

# Waits until an address answers with the version that was just built.
expect_version() {
  local url="$1" attempt version=""
  for ((attempt = 1; attempt <= answer_attempts; attempt++)); do
    version=$(curl -fsS --max-time 10 "$url" 2>/dev/null | jq -r .version) || version=""
    if [[ "$version" == "$TAG" ]]; then
      echo "Version $TAG answers."
      return
    fi
    sleep "$answer_wait_seconds"
  done
  echo "::error::Expected version $TAG, got '${version:-no answer}'"
  return 1
}

# The public address of the app, hidden from the log with its domain (the label has its own address).
read_address() {
  host=$(az containerapp show "${on_app[@]}" --only-show-errors \
    --query properties.configuration.ingress.fqdn --output tsv)
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then printf '::add-mask::%s\n' "$host" "${host#*.}"; fi
}

push() {
  local app existing
  az acr login --name "$REGISTRY" --only-show-errors
  for app in api worker; do
    existing=$(docker manifest inspect "$server/readings-$app:$TAG" >/dev/null 2>&1 && echo yes || echo no)
    if [[ "$existing" == yes ]]; then
      echo "readings-$app:$TAG is already in the registry: a tag is never pushed twice."
      continue
    fi
    docker load --quiet --input "images/$app.tar"
    docker tag "readings-$app:$TAG" "$server/readings-$app:$TAG"
    docker push --quiet "$server/readings-$app:$TAG" >/dev/null
    echo "Pushed readings-$app:$TAG."
  done
}

stage() {
  local -a serving
  find_revisions "properties.trafficWeight > \`0\`"
  serving=("${found[@]}")
  if ((${#serving[@]} != 1)); then
    echo "::error::${#serving[@]} revisions share the traffic: give it all to one, then run this again"
    return 1
  fi

  find_revisions "name == '$revision'"
  if ((${#found[@]} > 0)); then
    echo "The revision of $TAG already exists."
  else
    # Pin the traffic to the current revision first, so that the new one gets none.
    az containerapp revision set-mode "${on_app[@]}" --mode multiple --only-show-errors --output none
    az containerapp ingress traffic set "${on_app[@]}" --revision-weight "${serving[0]}=100" \
      --only-show-errors --output none
    az containerapp update "${on_app[@]}" --image "$server/readings-api:$TAG" \
      --revision-suffix "$suffix" --only-show-errors --output none
    echo "Deployed a revision of $TAG without traffic."
  fi

  az containerapp revision label add "${on_app[@]}" --revision "$revision" --label "$label" --yes \
    --only-show-errors --output none
  read_address
  expect_version "https://${host/./---$label.}/"
}

promote() {
  : "${MANUAL_JOB:?}" "${SCHEDULED_JOB:?}"
  local -a previous weights
  local name job
  find_revisions "properties.trafficWeight > \`0\` && name != '$revision'"
  previous=("${found[@]}")
  weights=("$revision=100")
  for name in "${previous[@]}"; do weights+=("$name=0"); done

  az containerapp ingress traffic set "${on_app[@]}" --revision-weight "${weights[@]}" \
    --only-show-errors --output none
  read_address
  expect_version "https://$host/"

  for job in "$MANUAL_JOB" "$SCHEDULED_JOB"; do
    az containerapp job update --name "$job" --resource-group "$RESOURCE_GROUP" \
      --image "$server/readings-worker:$TAG" --only-show-errors --output none
  done
  echo "The jobs run $TAG."

  # The previous revision stays active, for a rollback; older ones would only cost money. A
  # second run of the same commit finds no previous one, and then stops nothing.
  if ((${#previous[@]} == 0)); then return; fi
  find_revisions 'properties.active'
  for name in "${found[@]}"; do
    if [[ "$name" == "$revision" || " ${previous[*]} " == *" $name "* ]]; then continue; fi
    az containerapp revision deactivate "${on_app[@]}" --revision "$name" --only-show-errors --output none
    echo "Stopped an older revision."
  done
}

case "${1:-}" in
  push | stage | promote) "$1" ;;
  *)
    echo "usage: deploy-images.sh push|stage|promote" >&2
    exit 2
    ;;
esac
