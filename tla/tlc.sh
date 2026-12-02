#!/usr/bin/env bash
# 使い方: tla/tlc.sh <Spec.tla> <Config.cfg>
# PlusCal を含む場合は TLA+ に変換（pcal.trans）してから、TLC でモデル検査する。
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if   [ -x "$root/.tools/jre/Contents/Home/bin/java" ]; then JAVA="$root/.tools/jre/Contents/Home/bin/java"
elif [ -x "$root/.tools/jre/bin/java" ];               then JAVA="$root/.tools/jre/bin/java"
else JAVA=java; fi
JAR="$root/.tools/tla2tools.jar"

spec="$1"; cfg="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
cd "$(dirname "$spec")"
base="$(basename "$spec")"
if grep -q -- "--algorithm" "$base"; then
  "$JAVA" -cp "$JAR" pcal.trans -nocfg "$base" >/dev/null
fi
# -deadlock: 全スレッド終了で止まるのはデッドロックではないので検査しない
"$JAVA" -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -deadlock -cleanup -workers 1 \
  -config "$cfg" "$base"
