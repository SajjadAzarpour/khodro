#!/usr/bin/env bash
# Copy specific artifacts from the Gradle cache into the local Maven mirror.
#
# Usage: seed_artifact.sh <group> <artifact> [version]
#   With no version, every cached version of the artifact is copied.
#
# Used to patch the mirror with individual artifacts that the bulk
# tools/seed_local_maven.sh run did not reach.
set -u

if [ "$#" -lt 2 ]; then
  echo "usage: seed_artifact.sh <group> <artifact> [version]"
  exit 2
fi

REPO="${MIRROR_REPO:-/f/Khodro/local-maven-repo}"
CACHE="$HOME/.gradle/caches/modules-2/files-2.1"

group="$1"; artifact="$2"; version="${3:-}"

src_root="$CACHE/$group/$artifact"
[ -d "$src_root" ] || { echo "not cached: $group:$artifact"; exit 1; }

if [ -n "$version" ]; then
  versions=("$version")
else
  versions=()
  for v in "$src_root"/*; do
    [ -d "$v" ] && versions+=("$(basename "$v")")
  done
fi

for ver in "${versions[@]}"; do
  vdir="$src_root/$ver"
  [ -d "$vdir" ] || { echo "missing version: $group:$artifact:$ver"; continue; }

  dst="$REPO/$(echo "$group" | tr '.' '/')/$artifact/$ver"
  mkdir -p "$dst"

  copied=0
  for f in $(find "$vdir" -type f \( -name "*.jar" -o -name "*.pom" -o -name "*.module" \) \
               ! -name "*-sources.jar" ! -name "*-javadoc.jar" 2>/dev/null); do
    cp -n "$f" "$dst/" 2>/dev/null && copied=$((copied + 1))
  done
  echo "$group:$artifact:$ver -> copied $copied file(s)"
done
