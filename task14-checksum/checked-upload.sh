#!/usr/bin/env bash
# checked-upload.sh — загрузка с проверкой контрольной суммы на приёме
# Сумма из вывода: shasum -a 256 myapp-1.0.1.tar.gz
# Пароль берётся из переменной окружения ARTIFACTORY_PASSWORD
PASSWORD="${ARTIFACTORY_PASSWORD:?задайте переменную ARTIFACTORY_PASSWORD}"
SUM="f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"

curl -u admin:$PASSWORD \
  -H "X-Checksum-Sha256:$SUM" \
  -T myapp-1.0.1.tar.gz \
  -w "\nHTTP-код: %{http_code}\n" \
  http://localhost:8081/artifactory/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz
