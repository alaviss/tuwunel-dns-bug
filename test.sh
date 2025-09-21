#!/usr/bin/env bash

tuwunel_image=ghcr.io/matrix-construct/tuwunel:v1.4.2
node_image=registry.access.redhat.com/ubi10/nodejs-22-minimal:latest
tool_image=registry.access.redhat.com/ubi10:latest
as_token=test_token_as
network=
common_flags=(
  --detach
  --rm
  --security-opt=label=disable
  --log-driver=k8s-file
  --log-opt=path="$PWD/containers.log"
)
curl_retry=(
  --retry 3
  --retry-delay 3
  --retry-all-errors
)
containers=()
tool_container=
cleanup() {
  if [[ ${#containers[@]} -gt 0 ]]; then
    echo "Stopping spawned containers"
    podman stop --ignore "${containers[@]}"
  fi
  if [[ -n "$network" ]]; then
    echo "Removing network $network"
    podman network rm --force "$network"
  fi
}

run() {
  (
    set -x
    exec "$@"
  )
}

run_tool() {
  if [[ -z "$tool_container" ]]; then
    echo "Error: tool container has not been configured"
  fi

  run podman exec -i "$tool_container" "$@"
}

trap cleanup EXIT INT

set -euo pipefail

echo "Creating temporary network"
network=$(run podman network create --internal)
echo "Created network $network"

common_flags+=(--network="$network")

echo "Starting Tuwunel"
containers+=(
  "$(run podman run \
    "${common_flags[@]}" \
    --volume ./tuwunel.toml:/tuwunel.toml:ro \
    --env=TUWUNEL_CONFIG=/tuwunel.toml \
    --name=test-tuwunel \
    "$tuwunel_image")"
)
echo "Started Tuwunel as ${containers[-1]}"

echo "Starting appservice ping receiver"
receiver=$(run podman run \
  "${common_flags[@]}" \
  --volume ./index.mjs:/app/index.mjs:ro \
  --name=test-appservice \
  "$node_image" \
  node /app/index.mjs)
containers+=("$receiver")
echo "Started ping receiver as ${containers[-1]}"

echo "Starting tool container"
tool_container=$(run podman run \
  "${common_flags[@]}" \
  --init \
  "$tool_image" \
  sh -c "sleep infinity & wait")
containers+=("$tool_container")
echo "Started tool container as ${containers[-1]}"

echo "Check server version"
run_tool curl "${curl_retry[@]}" --fail-with-body http://test-tuwunel:8008/_matrix/federation/v1/version
echo

echo "Manually ping appservice"
run_tool curl -v "${curl_retry[@]}" --fail-with-body http://test-appservice:8000/_matrix/app/v1/ping
echo

echo "Ping appservice via Tuwunel"
run_tool curl --fail-with-body -d'{}' -H "Authorization: Bearer $as_token" http://test-tuwunel:8008/_matrix/client/v1/appservice/test/ping
echo

echo "Restarting appservice receiver"
run podman stop "$receiver"
receiver=$(run podman run \
  "${common_flags[@]}" \
  --volume ./index.mjs:/app/index.mjs:ro \
  --name=test-appservice \
  "$node_image" \
  node /app/index.mjs)
containers+=("$receiver")
echo "Started ping receiver as ${containers[-1]}"

echo "Manually ping appservice (again)"
run_tool curl -v "${curl_retry[@]}" --fail-with-body http://test-appservice:8000/_matrix/app/v1/ping
echo

echo "Ping appservice via Tuwunel (again)"
run_tool curl "${curl_retry[@]}" --fail-with-body -d'{}' -H "Authorization: Bearer $as_token" http://test-tuwunel:8008/_matrix/client/v1/appservice/test/ping
echo
