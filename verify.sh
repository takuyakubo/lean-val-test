#!/usr/bin/env bash
# すべての検証を通しで実行する
set -euo pipefail
cd "$(dirname "$0")"

echo "== 1. Lean: 境界付き探索 + 証明チェック =="
lake build

echo
echo "== 2. Lean: 差分テスト用の期待値を生成 =="
lake exe gencases

echo
echo "== 3. Python: 再現テスト + 差分テスト =="
uv run pytest -v

if [ -f .tools/tla2tools.jar ]; then
  echo
  echo "== 4. TLA+: TLC でモデル検査（tla/setup.sh 済みの場合のみ）=="
  ./tla/run_all.sh
fi
