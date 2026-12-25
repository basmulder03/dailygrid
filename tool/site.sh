#!/usr/bin/env bash
# Builds the website in site/ in Docker: the puzzle engine with Flutter's Dart, the rest with Node.
# Usage: tool/site.sh {check|parity|extract|shell}
set -euo pipefail

usage() {
  echo "usage: tool/site.sh {check|parity|extract|shell}" >&2
  exit 2
}

[ $# -eq 1 ] || usage
tty=()
# What the Dart image does first, if anything.
dart=""
case "$1" in
  check)
    dart="dart compile js -O2 --no-source-maps -o build/site/engine.js site/dart/engine.dart && cp build/site/engine.js site/public/"
    cmd="node dart/smoke.js && npm ci && npm run lint && npm test && npm run check:i18n && npm run build -- --base-href /dailygrid/"
    ;;
  parity)
    dart="dart run site/dart/parity.dart > build/site/vm.txt && dart compile js -O2 --no-source-maps -o build/site/parity.js site/dart/parity.dart"
    cmd="cd ../build/site && node -e 'globalThis.self = globalThis; require(\"./parity.js\")' > js.txt && test -s vm.txt && diff vm.txt js.txt && wc -l vm.txt"
    ;;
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

if [ -n "$dart" ]; then
  # The same image as tool/dev.sh.
  docker build -q -t dailygrid-dev - < "$root/Dockerfile" > /dev/null
  docker run --rm --memory 4g -v "$root":/app -w /app -v dailygrid-pub:/root/.pub-cache \
    dailygrid-dev bash -c "flutter pub get && mkdir -p build/site && $dart"
fi

exec docker run --rm --memory 4g "${tty[@]}" "${user[@]}" \
  -v "$root":/app -w /app/site \
  -v dailygrid-npm:/root/.npm \
  "$image" bash -c "$cmd"
