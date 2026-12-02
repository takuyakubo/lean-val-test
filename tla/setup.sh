#!/usr/bin/env bash
# TLA+ のツール（tla2tools.jar）と、必要なら Java 実行環境を .tools/ に取得する。
# システムには何もインストールしない（brew 等で java を入れてあればそれを使う）。
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tools

if [ ! -f .tools/tla2tools.jar ]; then
  echo "downloading tla2tools.jar ..."
  curl -fsSL -o .tools/tla2tools.jar \
    https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
fi

if command -v java >/dev/null 2>&1 && java -version >/dev/null 2>&1; then
  echo "using system java"
elif [ ! -d .tools/jre ]; then
  case "$(uname -s)" in Darwin) os=mac ;; Linux) os=linux ;; *) echo "unsupported OS"; exit 1 ;; esac
  case "$(uname -m)" in arm64|aarch64) arch=aarch64 ;; x86_64) arch=x64 ;; *) echo "unsupported arch"; exit 1 ;; esac
  echo "downloading Temurin JRE 21 ($os/$arch) ..."
  curl -fsSL -o .tools/jre.tar.gz \
    "https://api.adoptium.net/v3/binary/latest/21/ga/${os}/${arch}/jre/hotspot/normal/eclipse"
  mkdir -p .tools/jre
  tar -xzf .tools/jre.tar.gz -C .tools/jre --strip-components=1
  rm .tools/jre.tar.gz
fi
echo "ok"
