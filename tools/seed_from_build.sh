#!/usr/bin/env bash
# Seed the local Maven mirror with everything a Gradle build needs.
#
# Repeatedly runs `flutter build apk --debug`, parses "Could not find
# <group>:<artifact>:<version>" from the Gradle failure output, copies each
# missing artifact out of the Gradle cache into local-maven-repo/, and retries.
# Converges when the build succeeds or no new artifact can be cached.
#
# Why: the build environment's HTTP proxy returns empty bodies for dl.google.com,
# so Gradle cannot download dependencies. Everything needed is already in the
# local Gradle cache, but Gradle's modules-2 cache has no metadata index, so a
# file-based Maven repository (this mirror) is the only way to resolve it.
#
# Usage: tools/seed_from_build.sh [max_rounds]
set -u

cd "$(dirname "$0")/.." || exit 1

REPO="$PWD/local-maven-repo"
CACHE="$HOME/.gradle/caches/modules-2/files-2.1"
MAX_ROUNDS="${1:-40}"

copy_one() {
  local group="$1" artifact="$2" version="$3"
  local src="$CACHE/$group/$artifact/$version"
  [ -d "$src" ] || return 1

  local dst="$REPO/$(echo "$group" | tr '.' '/')/$artifact/$version"
  mkdir -p "$dst"

  local found=0
  # Cache layout is <group>/<artifact>/<version>/<sha1-hash>/<file>, so match
  # recursively (-maxdepth 1 would only ever see the hash directory).
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    cp -n "$f" "$dst/" 2>/dev/null && found=1
  done < <(find "$src" -type f \
             \( -name '*.jar' -o -name '*.aar' -o -name '*.pom' -o -name '*.module' \) \
             ! -name '*-sources.jar' ! -name '*-javadoc.jar' 2>/dev/null)

  [ "$found" -eq 1 ]
}

# Copy every cached version of one group:artifact, tolerating a missing version.
# Used by --bulk to mirror whole artifact trees up front.
copy_all_versions() {
  local group="$1" artifact="$2"
  local src="$CACHE/$group/$artifact"
  [ -d "$src" ] || return 1

  local found=0
  while IFS= read -r version; do
    [ -n "$version" ] || continue
    copy_one "$group" "$artifact" "$version" && found=1
  done < <(find "$src" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null)

  [ "$found" -eq 1 ]
}

# Mirror entire groups from the Gradle cache.
#
# Needed because the incremental loop only seeds coordinates that Gradle names
# in an error message. Some failures instead complain about a *missing variant*
# of an artifact that was never mentioned by coordinate -- for example
# "Unable to find a variant with the requested capability:
# org.jetbrains.kotlin:kotlin-gradle-plugin-api-gradle76". That artifact is in
# the cache but no error ever names it, so the loop can never converge. Copying
# the whole group up front sidesteps the problem.
bulk_seed() {
  local seeded=0
  # Gradle's own build-logic dependencies (Kotlin DSL, plugin API) live under
  # org.jetbrains.kotlin and are the usual source of variant-resolution gaps.
  local groups=(
    "org.jetbrains.kotlin:kotlin-gradle-plugin"
    "org.jetbrains.kotlin:kotlin-gradle-plugin-api"
    "org.jetbrains.kotlin:kotlin-gradle-plugin-model"
    "org.jetbrains.kotlin:kotlin-gradle-plugin-annotations"
    "org.jetbrains.kotlin:kotlin-stdlib"
    "org.jetbrains.kotlin:kotlin-stdlib-common"
    "org.jetbrains.kotlin:kotlin-stdlib-jdk7"
    "org.jetbrains.kotlin:kotlin-stdlib-jdk8"
    "org.jetbrains.kotlin:kotlin-reflect"
    "org.jetbrains.kotlin:kotlin-script-runtime"
    "org.jetbrains.kotlin:kotlin-compiler-embeddable"
    "org.jetbrains.kotlin:kotlin-daemon-embeddable"
    "org.jetbrains.kotlin:kotlin-native-utils"
    "org.jetbrains.kotlin:kotlin-util-io"
    "org.jetbrains.kotlin:kotlin-util-klib"
    "org.jetbrains.kotlin:kotlin-tooling-core"
    "org.jetbrains.kotlin:kotlin-klib-commonizer-api"
  )

  for entry in "${groups[@]}"; do
    IFS=':' read -r g a <<<"$entry"
    if copy_all_versions "$g" "$a"; then
      echo "  bulk-seeded $entry"
      seeded=1
    fi
  done

  [ "$seeded" -eq 1 ]
}

if [ "${1:-}" = "--bulk" ]; then
  echo "Bulk-seeding local mirror from Gradle cache…"
  bulk_seed || echo "  nothing to bulk-seed"
  echo "Bulk seed complete. Run '$0' to verify with an incremental build."
  exit 0
fi

for round in $(seq 1 "$MAX_ROUNDS"); do
  out=$(flutter build apk --debug 2>&1)
  status=$?

  if [ "$status" -eq 0 ]; then
    echo "BUILD SUCCEEDED after $((round - 1)) seeding round(s)"
    exit 0
  fi

  # Collect unique missing coordinates. Gradle phrases these two ways:
  #   Could not find gradle-8.7.3.jar (com.android.tools.build:gradle:8.7.3).
  #   Could not find interpolator-1.0.0.aar (androidx.interpolator:interpolator:1.0.0).
  # The trailing [.:] strips the sentence-ending period.
  mapfile -t missing < <(
    printf '%s\n' "$out" \
      | grep -oE '\((com\.android[^)]*|androidx[^)]*|org\.jetbrains[^)]*|com\.google[^)]*)\)' \
      | tr -d '()' \
      | sed 's/[.:]$//' \
      | sort -u
  )

  if [ "${#missing[@]}" -eq 0 ]; then
    echo "No further missing artifacts detected; stopping."
    printf '%s\n' "$out" | tail -30
    exit 1
  fi

  progressed=0
  for coord in "${missing[@]}"; do
    IFS=':' read -r g a v <<<"$coord"
    if copy_one "$g" "$a" "$v"; then
      echo "  seeded $coord"
      progressed=1
    else
      echo "  NOT CACHED: $coord"
    fi
  done

  if [ "$progressed" -eq 0 ]; then
    echo "Round $round made no progress; a required artifact is not in the cache."
    exit 1
  fi
done

echo "Reached max rounds ($MAX_ROUNDS) without success."
exit 1
