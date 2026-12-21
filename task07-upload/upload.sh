#!/usr/bin/env bash
# upload.sh — публикация готового архива в Artifactory
# Пароль администратора не храню в файле, он берётся из переменной окружения:
#   export ARTIFACTORY_PASSWORD='пароль из задания 3'
PASSWORD="${ARTIFACTORY_PASSWORD:?задайте переменную ARTIFACTORY_PASSWORD}"
VERSION="1.0.0"

curl -u admin:$PASSWORD -T myapp-$VERSION.tar.gz \
  http://localhost:8081/artifactory/myapp-local/myapp/$VERSION/myapp-$VERSION.tar.gz
