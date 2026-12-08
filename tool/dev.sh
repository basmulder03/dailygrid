#!/usr/bin/env bash
# Runs Flutter in Docker. Usage: tool/dev.sh {analyze|test|apk|shell}
set -euo pipefail

usage() {
  echo "usage: tool/dev.sh {analyze|test|apk|shell}" >&2
  exit 2
}

[ $# -eq 1 ] || usage
tty=()
case "$1" in
  analyze) cmd="flutter pub get && dart format --output=none --set-exit-if-changed lib test && flutter analyze" ;;
  test) cmd="flutter test" ;;
  apk)
    # In the user-level file so it also covers Flutter's own Gradle build, which
    # would otherwise start a second JVM for the Kotlin daemon.
    cmd="echo kotlin.compiler.execution.strategy=in-process > /root/.gradle/gradle.properties && flutter build apk --debug"
    ;;
  shell)
    cmd="exec bash"
    tty=(-i)
    if [ -t 0 ]; then tty=(-it); fi
    ;;
  *) usage ;;
esac

root="$(cd "$(dirname "$0")/.." && pwd)"
image=dailygrid-dev
docker build -q -t "$image" - < "$root/Dockerfile" > /dev/null

# The volumes keep downloads and the local debug signing key between runs.
exec docker run --rm "${tty[@]}" \
  -v "$root":/app -w /app \
  -v dailygrid-pub:/root/.pub-cache \
  -v dailygrid-gradle:/root/.gradle \
  -v dailygrid-android:/root/.android \
  "$image" bash -c "$cmd"
