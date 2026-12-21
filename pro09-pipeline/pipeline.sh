#!/usr/bin/env bash
# pipeline.sh — мини-CI/CD: публикация, деплой, проверка
# Использование: ./pipeline.sh <версия>
set -euo pipefail

cd "$(dirname "$0")"

VERSION="${1:?Использование: ./pipeline.sh <версия>}"

echo "=== Этап 1: публикация $VERSION ==="
# 1. Скрипт публикации из pro02, версия передаётся аргументом
../pro02-publish/publish.sh "$VERSION"

echo "=== Этап 2: деплой ==="
# 2. Скрипт деплоя из pro03
../pro03-deploy/deploy.sh

echo "=== Этап 3: проверка ==="
ACTUAL=$(cat ../pro03-deploy/deploy/VERSION)
# 3. Развёрнутая версия должна совпасть с запрошенной
if [[ "$ACTUAL" == "$VERSION" ]]; then
  echo "OK: в продуктиве версия $ACTUAL"
else
  echo "ПРОВАЛ: просили $VERSION, а развернулась $ACTUAL" >&2
  exit 1
fi
