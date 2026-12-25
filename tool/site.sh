#!/usr/bin/env bash
# Builds the website in site/ with Node in Docker. Usage: tool/site.sh {check|extract|shell}
set -euo pipefail

usage() {
  echo "usage: tool/site.sh {check|extract|shell}" >&2
  exit 2
}

[ $# -eq 1 ] || usage
tty=()
case "$1" in
  check) cmd="npm ci && npm run lint && npm test && npm run check:i18n && npm run build -- --base-href /dailygrid/" ;;
  extract) cmd="npm ci && npm run extract-i18n" ;;
  shell)
    cmd="exec bash"
    tty=(-i)
    if [ -t 0 ]; then tty=(-it); fi
    ;;
  *) usage ;;
esac

root="$(cd "$(dirname "$0")/.." && pwd)"
# The Node version also appears in site/deploy/pages.yml; change both together.
image=node:24.24.0@sha256:94e2ee3f505eff24c7ce2b866a6df9285f9652c42c9beefd1070ec3effc13e1f

# Files must end up owned by you. Rootless Docker maps the container's root to
# you (any other uid could not write here); otherwise run as your own uid.
user=()
if ! docker info -f '{{.SecurityOptions}}' | grep -q rootless; then
  user=(--user "$(id -u):$(id -g)" -e HOME=/tmp)
fi

exec docker run --rm --memory 4g "${tty[@]}" "${user[@]}" \
  -v "$root":/app -w /app/site \
  -v dailygrid-npm:/root/.npm \
  "$image" bash -c "$cmd"
