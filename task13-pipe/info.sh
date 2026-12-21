#!/usr/bin/env bash
# info.sh — выводит контрольную сумму артефакта
# Пароль берётся из переменной окружения ARTIFACTORY_PASSWORD (как в upload.sh)
PASSWORD="${ARTIFACTORY_PASSWORD:?задайте переменную ARTIFACTORY_PASSWORD}"

curl -s -u admin:$PASSWORD \
  http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz \
  | grep "sha256" | cut -d'"' -f4 | sort -u
