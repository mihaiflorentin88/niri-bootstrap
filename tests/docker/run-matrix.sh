#!/usr/bin/env bash
set -Eeuo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
distros=(debian ubuntu fedora arch opensuse void)
for distro in "${distros[@]}"; do
  image="niri-bootstrap-test-$distro"
  docker build -f "$root/tests/docker/Dockerfile.$distro" -t "$image" "$root"
  docker run --rm "$image"
done

docker build -f "$root/tests/docker/Dockerfile.config" -t niri-bootstrap-test-config "$root"
docker run --rm niri-bootstrap-test-config
