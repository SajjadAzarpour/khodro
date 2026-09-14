#!/usr/bin/env bash
# Seed a local Maven repository from the Gradle cache.
#
# Why: the sandbox HTTP proxy returns a 0-byte body for dl.google.com, so Gradle
# cannot download AGP. The needed artifacts already exist in ~/.gradle/caches,
# but Gradle's modules-2 cache lacks its metadata descriptor index, so Gradle
# cannot resolve them from cache either (even with org.gradle.offline=true).
# A file-based Maven repo lays them out in the standard .m2 structure that
# Gradle *can* resolve without any metadata index.
set -u

REPO="${1:-/f/Khodro/local-maven-repo}"
CACHE="$HOME/.gradle/caches/modules-2/files-2.1"

mkdir -p "$REPO"

count=0
for gdir in "$CACHE"/*/*; do
  [ -d "$gdir" ] || continue
  grp=$(basename "$(dirname "$gdir")")
  art=$(basename "$gdir")
  for vdir in "$gdir"/*; do
    [ -d "$vdir" ] || continue
    ver=$(basename "$vdir")

    jar=$(find "$vdir" -type f -name "*.jar" \
            ! -name "*-sources.jar" ! -name "*-javadoc.jar" 2>/dev/null | head -1)
    pom=$(find "$vdir" -type f -name "*.pom" 2>/dev/null | head -1)
    [ -n "$jar" ] || [ -n "$pom" ] || continue

    dst="$REPO/$(echo "$grp" | tr '.' '/')/$art/$ver"
    mkdir -p "$dst"
    [ -n "$jar" ] && cp -n "$jar" "$dst/" 2>/dev/null
    [ -n "$pom" ] && cp -n "$pom" "$dst/" 2>/dev/null
    count=$((count + 1))
  done
done

echo "seeded $count artifact versions into $REPO"
