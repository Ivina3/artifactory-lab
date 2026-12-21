# Artifactory: хранение артефактов

Домашнее задание 1: задания 1–15. Домашнее задание 2: задания pro1–pro10.

Выполнила: Краскова Евангелина

Репозиторий: https://github.com/Ivina3/artifactory-lab

## Что сделано

В первом задании подняла локальный стенд Artifactory OSS с PostgreSQL, создала репозиторий `myapp-local` и прошла базовый цикл: архив приложения, версии 1.0.0 и 1.0.1, sha256 и поиск AQL.

Во втором задании на том же стенде дописала скрипты чистки, публикации, деплоя и пайплайна. Завела пользователя `developer` без права удаления, remote-репозиторий `maven-central`, virtual-репозиторий `myapp-all` и пару `myapp-dev-local` / `myapp-prod-local`. Версию 1.2.0 перенесла из dev в prod без пересборки. Workflow для GitHub Actions лежит в `.github/workflows/publish.yml`.

Отчёт по заданиям 1–15 лежит в [REPORT.md](REPORT.md). Отчёт по pro1–pro10 лежит в [REPORT-HW2.md](REPORT-HW2.md). Картинки лежат в папке `screenshots/`.

## Как запустить стенд

Нужны Docker и Docker Compose. Из корня репозитория:

```bash
docker compose up -d
docker compose ps
```

Artifactory стартует несколько минут. Готовность:

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8082/router/api/v1/system/health
```

Интерфейс: http://localhost:8082  
API: http://localhost:8081

При первом входе мастер просит сменить пароль `admin`. Дальше пароль нужен в переменной окружения, в файлы я его не записывала:

```bash
export ARTIFACTORY_PASSWORD='пароль администратора'
export ART_PASSWORD="$ARTIFACTORY_PASSWORD"
```

Скрипты второго задания читают `ART_PASSWORD`.

## Скрипты

| Файл | Что делает |
|---|---|
| `task07-upload/upload.sh` | Публикует `myapp-1.0.0.tar.gz` в `myapp-local/myapp/1.0.0/` |
| `task13-pipe/info.sh` | Достаёт sha256 артефакта 1.0.0 конвейером `grep`, `cut`, `sort -u` |
| `task14-checksum/checked-upload.sh` | Загружает `myapp-1.0.1.tar.gz` с заголовком `X-Checksum-Sha256`. Верная сумма даёт 201, неверная — 409 |
| `pro01-cleanup/cleanup.sh` | Оставляет две последние версии myapp, остальные удаляет |
| `pro02-publish/publish.sh` | Пакует `myapp`, публикует версию и сверяет sha256 скачанного файла |
| `pro03-deploy/deploy.sh` | Находит последнюю версию и распаковывает её в `deploy/` |
| `pro09-pipeline/pipeline.sh` | Публикует версию, деплоит её и проверяет `deploy/VERSION` |
| `.github/workflows/publish.yml` | Собирает архив и публикует его в Artifactory при push в `main` |

Перед запуском `publish.sh` каталог `myapp` должен лежать в `pro02-publish`. Собранные архивы, `myapp/` и `deploy/` в git не попадают.

## Задания

Папки `task01-run` … `task15-aql` — базовые задания. Папки `pro01` … `pro10` — задания повышенной сложности.

Remote, virtual, пользователя и права в Artifactory OSS создавала в интерфейсе: REST API для этого доступен только в Pro.

Workflow ждёт секреты `ART_USER`, `ART_PASSWORD` и `ART_URL`. Локальный стенд с GitHub не виден, поэтому секреты я не заполняла.

Остановить стенд и удалить данные:

```bash
docker compose down -v
```
