#!/usr/bin/env bash
# publish.sh — упаковка и публикация артефакта с проверкой результата
# Использование: ./publish.sh <версия>
set -euo pipefail

cd "$(dirname "$0")"

VERSION="${1:?Использование: ./publish.sh <версия>}"
PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
ART_NAME="myapp-$VERSION.tar.gz"

# 1. Упаковка каталога myapp в архив
tar -czf "$ART_NAME" -C myapp .

# 2. Загружаем и запоминаем HTTP-код ответа
CODE=$(curl -s -u "admin:$PASSWORD" -o /dev/null -w "%{http_code}" \
  -T "$ART_NAME" \
  "$ART_URL/$REPO/myapp/$VERSION/$ART_NAME")

# 3. Успешная загрузка — 201
if [[ "$CODE" == "201" ]]; then
  echo "Опубликовано: $REPO/myapp/$VERSION/$ART_NAME"
else
  echo "Ошибка публикации: HTTP $CODE" >&2
  exit 1
fi

# Бонус: скачать обратно и сверить sha256
curl -fsS -u "admin:$PASSWORD" -o "/tmp/$ART_NAME" \
  "$ART_URL/$REPO/myapp/$VERSION/$ART_NAME"
LOCAL=$(sha256sum "$ART_NAME" | awk '{print $1}')
REMOTE=$(sha256sum "/tmp/$ART_NAME" | awk '{print $1}')
if [[ "$LOCAL" == "$REMOTE" ]]; then
  echo "sha256 совпал: $LOCAL"
else
  echo "sha256 не совпал: локально $LOCAL, на сервере $REMOTE" >&2
  exit 1
fi
