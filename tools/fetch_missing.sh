#!/usr/bin/env bash
# Re-run the offline gradle build; whenever it reports a missing artifact in
# local-maven-repo, fetch it from the Aliyun mirrors and retry.
cd /f/Khodro/android
for i in $(seq 1 25); do
  OUT=$(./gradlew -I offline-mirror.init.gradle :app:assembleDebug --console=plain 2>&1)
  if echo "$OUT" | grep -q "BUILD SUCCESSFUL"; then
    echo "BUILD SUCCESSFUL after $i attempts"; exit 0
  fi
  MISS=$(echo "$OUT" | grep "Could not find" | sed 's/.*find //; s/ (.*//' | sort -u)
  if [ -z "$MISS" ]; then
    echo "FAILURE unrelated to missing artifacts:"; echo "$OUT" | sed -n '/What went wrong/,/Try:/p' | head -30; exit 1
  fi
  for art in $MISS; do
    # art like foo-1.2.3.jar (group from the error line not available; infer from POM path search)
    base=${art%-*.*}        # strip -ver.ext? careful: name may contain dashes
    ext=${art##*.}
    # coordinates from the same message line: "name (group:name:version)"
    COORD=$(echo "$OUT" | grep "Could not find $art " | head -1 | sed 's/.*(\(.*\)).*/\1/')
    G=$(echo "$COORD" | cut -d: -f1 | tr . /)
    A=$(echo "$COORD" | cut -d: -f2)
    V=$(echo "$COORD" | cut -d: -f3)
    DIR="/f/Khodro/local-maven-repo/$G/$A/$V"
    mkdir -p "$DIR"
    ok=0
    for repo in google central; do
      URL="https://maven.aliyun.com/repository/$repo/$G/$A/$V/$art"
      code=$(curl -s --max-time 60 -o "$DIR/$art" -w "%{http_code}" "$URL")
      if [ "$code" = "200" ] || [ "$code" = "206" ]; then ok=1; break; fi
    done
    if [ $ok -eq 1 ]; then
      sz=$(stat -c%s "$DIR/$art" 2>/dev/null || echo 0)
      echo "fetched $COORD.$ext ($sz bytes)"
      # also grab pom + module if absent
      [ -f "$DIR/$A-$V.pom" ] || curl -s --max-time 30 -o "$DIR/$A-$V.pom" "https://maven.aliyun.com/repository/google/$G/$A/$V/$A-$V.pom"
    else
      echo "FAILED to fetch $art ($COORD)"; rm -f "$DIR/$art"; exit 2
    fi
  done
done
echo "gave up after 25 attempts"; exit 3
