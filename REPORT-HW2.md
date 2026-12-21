# Отчёт по лабораторной работе

Artifactory: хранение артефактов. Домашнее задание 2

Репозиторий: https://github.com/Ivina3/artifactory-lab

Выполнила: Краскова Евангелина



## Введение


В этой работе на локальном стенде JFrog Artifactory выполнены задания pro1–pro10. Стенд тот же, что в домашнем задании 1: Artifactory OSS и PostgreSQL 16 из docker-compose.yml. Репозиторий с заданиями: https://github.com/Ivina3/artifactory-lab.

Ниже по каждому заданию приведены скрипты, команды и результаты: чистка старых версий, публикация и деплой, права пользователя developer, пароль вне файлов, remote-репозиторий maven-central, virtual-репозиторий myapp-all, перенос версии 1.2.0 из dev в prod и workflow GitHub Actions. В ответах сервера время указано по UTC. Пароль в скрипты не записан, команды берут его из переменной ART_PASSWORD. Создание репозиториев, пользователя и прав в этой сборке OSS сделано в интерфейсе: REST API для этого отвечает, что функция есть только в Artifactory Pro.


## Задание pro1. Чистка старых версий


Сначала в myapp-local лежали 1.0.0, 1.0.1 и служебная папка 1.0.1-checked из первого задания. Папку 1.0.1-checked удалила, затем опубликовала 1.0.2, 1.0.3 и 1.0.4. После этого в каталоге myapp было пять версий.

```bash
$ curl -s -u admin:$ART_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/ | grep uri
    "uri" : "/1.0.0",
    "uri" : "/1.0.1",
    "uri" : "/1.0.2",
    "uri" : "/1.0.3",
    "uri" : "/1.0.4",
```

В cleanup.sh пароль берётся из ART_PASSWORD, удаление идёт методом DELETE. Скрипт сортирует версии и оставляет две последние.

```bash
$ cat cleanup.sh
#!/usr/bin/env bash
# cleanup.sh — оставляет 2 последние версии myapp, остальные удаляет
set -euo pipefail

PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
KEEP=2

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | grep -o '"uri" : "/[^"]*"' \
  | sed 's#"uri" : "/##; s#"##' \
  | sort -V)

total=$(echo "$versions" | wc -l | tr -d ' ')
echo "Найдено версий: $total, оставляем последние $KEEP"

to_delete=$(echo "$versions" | head -n "$((total - KEEP))")

for v in $to_delete; do
  curl -fsS -u "admin:$PASSWORD" -X DELETE -o /dev/null "$ART_URL/$REPO/myapp/$v/"
  echo "Удалено: $v"
done
$ ./cleanup.sh
Найдено версий: 5, оставляем последние 2
Удалено: 1.0.0
Удалено: 1.0.1
Удалено: 1.0.2
$ curl -s -u admin:$ART_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/ | grep uri
    "uri" : "/1.0.3",
    "uri" : "/1.0.4",
```

Остались только 1.0.3 и 1.0.4. Количество удаляемых версий считается как total минус KEEP, без head -n -2.


## Задание pro2. Скрипт публикации


publish.sh пакует каталог myapp, загружает архив и считает успехом код 201. В конец добавлена обратная загрузка и сверка sha256. Пароль скрипт берёт из ART_PASSWORD.

```bash
$ cat publish.sh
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

tar -czf "$ART_NAME" -C myapp .

CODE=$(curl -s -u "admin:$PASSWORD" -o /dev/null -w "%{http_code}" \
  -T "$ART_NAME" \
  "$ART_URL/$REPO/myapp/$VERSION/$ART_NAME")

if [[ "$CODE" == "201" ]]; then
  echo "Опубликовано: $REPO/myapp/$VERSION/$ART_NAME"
else
  echo "Ошибка публикации: HTTP $CODE" >&2
  exit 1
fi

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
$ ./publish.sh 1.1.0
Опубликовано: myapp-local/myapp/1.1.0/myapp-1.1.0.tar.gz
sha256 совпал: 9d2ffbda96ef5d113a24ff7f3b21dc9070301470651dcafa6ce922b1350ef878
$ ART_PASSWORD=wrong ./publish.sh 1.1.0
Ошибка публикации: HTTP 401
exit=1
```

С неверным паролем скрипт пишет про ошибку и выходит с кодом 1.


## Задание pro3. Скрипт деплоя


deploy.sh берёт последнюю строку отсортированного списка командой tail -n 1 и распаковывает архив через tar -xzf. Сначала последней была 1.1.0.

```bash
$ cat deploy.sh
#!/usr/bin/env bash
# deploy.sh — находит последнюю версию myapp и распаковывает в deploy/
set -euo pipefail

cd "$(dirname "$0")"

PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | grep -o '"uri" : "/[^"]*"' \
  | sed 's#"uri" : "/##; s#"##' \
  | sort -V)

latest=$(echo "$versions" | tail -n 1)
echo "Последняя версия: $latest"

file="myapp-$latest.tar.gz"
curl -fsS -u "admin:$PASSWORD" -o "/tmp/$file" \
  "$ART_URL/$REPO/myapp/$latest/$file"

rm -rf deploy && mkdir deploy
tar -xzf "/tmp/$file" -C deploy

echo "Развёрнута версия: $(cat deploy/VERSION)"
$ ./deploy.sh
Последняя версия: 1.1.0
Развёрнута версия: 1.1.0
$ cat deploy/VERSION
1.1.0
$ cat deploy/main.py
print('hello from myapp v1.1.0')
```

Потом опубликовала 1.1.1 и снова запустила деплой. Развернулась уже новая версия.

```bash
$ ./publish.sh 1.1.1
Опубликовано: myapp-local/myapp/1.1.1/myapp-1.1.1.tar.gz
sha256 совпал: 524ecd44c8e1aae027ca885f1660161644174459a0d308872b77fafe4590238a
$ ./deploy.sh
Последняя версия: 1.1.1
Развёрнута версия: 1.1.1
$ cat deploy/VERSION
1.1.1
$ cat deploy/main.py
print('hello from myapp v1.1.1')
```


## Задание pro4. Права доступа


В интерфейсе создала пользователя developer и разрешение myapp-dev на репозиторий myapp-local. У developer отмечены Read и Deploy/Cache, право Delete/Overwrite не отмечено. Загрузка прошла с кодом 201, удаление сервер отклонил с кодом 403. Тестовый файл потом удалила под admin.

```bash
$ curl -u developer:$DEV_PASSWORD -T test.txt -w "\nHTTP-код: %{http_code}\n" http://localhost:8081/artifactory/myapp-local/developer-test/test.txt
HTTP-код: 201
$ curl -u developer:$DEV_PASSWORD -X DELETE -w "\nHTTP-код: %{http_code}\n" http://localhost:8081/artifactory/myapp-local/developer-test/test.txt
{
  "errors" : [ {
    "status" : 403,
    "message" : "Artifact deletion error: Not enough permissions to delete/overwrite all artifacts under 'myapp-local/developer-test/test.txt' (user: 'developer' needs DELETE permission)."
  } ]
}
HTTP-код: 403
```

Пользователю CI не дают право удалять, потому что пайплайн должен только класть новые сборки. Если учётка утечёт или шаг ошибётся, без Delete она не сотрёт уже опубликованные версии. Удаление остаётся у администратора.


## Задание pro5. Пароль вне скриптов


В publish.sh пароль не хранится в файле. Строка такая:

```bash
PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"
```

С заданной переменной публикация 1.2.0 прошла. Без переменной скрипт остановился.

```bash
$ ./publish.sh 1.2.0
Опубликовано: myapp-local/myapp/1.2.0/myapp-1.2.0.tar.gz
sha256 совпал: 2aba9af3a9b209a10367ba8997a032b11322303725ee5d57c24b66c5ed679821
$ env -u ART_PASSWORD ./publish.sh 1.2.0
./publish.sh: line 9: ART_PASSWORD: Задайте переменную ART_PASSWORD
exit=1
```

Второй способ — файл ~/.netrc с правами 600. После этого curl -n сам подставляет логин.

```bash
$ ls -l ~/.netrc
-rw------- 1 ubuntu ubuntu 57 Dec 21 12:20 /home/ubuntu/.netrc
$ curl -n -s http://localhost:8081/artifactory/api/repositories
[ {
  "key" : "example-repo-local",
  "description" : "Example artifactory repository",
  "type" : "LOCAL",
  "url" : "http://localhost:8081/artifactory/example-repo-local",
  "packageType" : "Generic"
}, {
  "key" : "myapp-local",
  "description" : "",
  "type" : "LOCAL",
  "url" : "http://localhost:8081/artifactory/myapp-local",
  "packageType" : "Generic"
} ]
```

Для CI-сервера выбрала бы переменную окружения или секреты CI. Файл ~/.netrc лежит в домашнем каталоге одной машины, а runner каждый раз чистый. Секрет подставляется только на время job и не попадает в git.


## Задание pro6. Remote-репозиторий и кэш


В интерфейсе создала remote-репозиторий maven-central типа Maven с адресом https://repo1.maven.org/maven2. Один и тот же jar скачала дважды.

```bash
$ time curl -s -u admin:$ART_PASSWORD -o /dev/null -w "HTTP %{http_code} size %{size_download}\n" http://localhost:8081/artifactory/maven-central/junit/junit/4.13.2/junit-4.13.2.jar
HTTP 200 size 384581
real 0.037
$ time curl -s -u admin:$ART_PASSWORD -o /dev/null -w "HTTP %{http_code} size %{size_download}\n" http://localhost:8081/artifactory/maven-central/junit/junit/4.13.2/junit-4.13.2.jar
HTTP 200 size 384581
real 0.009
```

Первый запрос занял 0.037 с, второй 0.009 с. Файл появился в кэше maven-central-cache (рисунок 1).


Рисунок 1 – Кэш maven-central с файлом junit-4.13.2.jar

Файл: screenshots/hw2-cache.png


Local хранит то, что загрузили сами. Remote сам ходит на внешний адрес: первый запрос скачивает файл с Maven Central, следующие отдаёт уже из своего кэша.


## Задание pro7. Virtual-репозиторий


Создала virtual-репозиторий myapp-all типа Maven и включила в него maven-central. В сам virtual ничего не загружала, но jar отдался с кодом 200.

```bash
$ curl -s -u admin:$ART_PASSWORD -o /dev/null -w "%{http_code}\n" http://localhost:8081/artifactory/myapp-all/junit/junit/4.13.2/junit-4.13.2.jar
200
```

Если один и тот же путь есть и в local, и в remote, Artifactory вернёт файл из того репозитория, который стоит раньше в списке virtual. Порядок важен из-за dependency confusion: если внешний репозиторий проверяется первым, чужой пакет с тем же именем может подменить внутренний. Поэтому свой local ставят выше remote.


## Задание pro8. Перенос версии из dev в prod


Создала два Generic-репозитория: myapp-dev-local и myapp-prod-local. Версию 1.2.0 опубликовала в dev, скачала тот же архив и загрузила его в prod без пересборки. sha256 совпал.

```bash
$ curl -s -u admin:$ART_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-dev-local/myapp/1.2.0/myapp-1.2.0.tar.gz | grep sha256
    "sha256" : "b5924f0dadab37f269d2f1de29bcf5af7f697a945cc25fac5da07870e9965c12"
    "sha256" : "b5924f0dadab37f269d2f1de29bcf5af7f697a945cc25fac5da07870e9965c12"
$ curl -s -u admin:$ART_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-prod-local/myapp/1.2.0/myapp-1.2.0.tar.gz | grep sha256
    "sha256" : "b5924f0dadab37f269d2f1de29bcf5af7f697a945cc25fac5da07870e9965c12"
    "sha256" : "b5924f0dadab37f269d2f1de29bcf5af7f697a945cc25fac5da07870e9965c12"
$ shasum -a 256 promo.tar.gz
b5924f0dadab37f269d2f1de29bcf5af7f697a945cc25fac5da07870e9965c12  promo.tar.gz
```

Если для прода собрать архив заново, это уже другой файл: может уехать другой коммит, другие зависимости или другое время сборки. В prod должен попасть тот бинарник, который уже проверили в dev.


## Задание pro9. Пайплайн публикации и деплоя


pipeline.sh вызывает publish.sh, затем deploy.sh и сравнивает запрошенную версию с deploy/VERSION. Из-за set -euo pipefail прогон останавливается на первой ошибке.

```bash
$ cat pipeline.sh
#!/usr/bin/env bash
# pipeline.sh — мини-CI/CD: публикация, деплой, проверка
# Использование: ./pipeline.sh <версия>
set -euo pipefail

cd "$(dirname "$0")"

VERSION="${1:?Использование: ./pipeline.sh <версия>}"

echo "=== Этап 1: публикация $VERSION ==="
../pro02-publish/publish.sh "$VERSION"

echo "=== Этап 2: деплой ==="
../pro03-deploy/deploy.sh

echo "=== Этап 3: проверка ==="
ACTUAL=$(cat ../pro03-deploy/deploy/VERSION)
if [[ "$ACTUAL" == "$VERSION" ]]; then
  echo "OK: в продуктиве версия $ACTUAL"
else
  echo "ПРОВАЛ: просили $VERSION, а развернулась $ACTUAL" >&2
  exit 1
fi
$ ./pipeline.sh 1.3.0
=== Этап 1: публикация 1.3.0 ===
Опубликовано: myapp-local/myapp/1.3.0/myapp-1.3.0.tar.gz
sha256 совпал: abd02db936a2c18970fb56d85ed579c3524e163b5007d9f5f737ac04c3a2da66
=== Этап 2: деплой ===
Последняя версия: 1.3.0
Развёрнута версия: 1.3.0
=== Этап 3: проверка ===
OK: в продуктиве версия 1.3.0
```

Проверка без каталога myapp упала на публикации, код выхода 2.

```bash
$ ./pipeline.sh 9.9.9
=== Этап 1: публикация 9.9.9 ===
tar: myapp: Cannot open: No such file or directory
tar: Error is not recoverable: exiting now
exit=2
```


## Задание pro10. GitHub Actions


Заполнила publish.yml и положила его в .github/workflows/publish.yml. Архив пакуется командой tar, загрузка идёт флагом -T, успех — код 201. Адрес и пароль workflow берёт из секретов репозитория.

```bash
name: publish

on:
  push:
    branches: [main]

jobs:
  build-and-publish:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Подготовить приложение
        run: |
          mkdir myapp
          echo "print('hello from CI')" > myapp/main.py
          echo "${{ github.run_number }}" > myapp/VERSION

      - name: Упаковать артефакт
        run: tar -czf myapp-${{ github.run_number }}.tar.gz -C myapp .

      - name: Опубликовать в Artifactory
        run: |
          CODE=$(curl -s -o /dev/null -w "%{http_code}" \
            -u "${{ secrets.ART_USER }}:${{ secrets.ART_PASSWORD }}" \
            -T myapp-${{ github.run_number }}.tar.gz \
            "${{ secrets.ART_URL }}/myapp-local/myapp/${{ github.run_number }}/myapp-${{ github.run_number }}.tar.gz")
          if [ "$CODE" != "201" ]; then
            echo "Публикация не удалась: HTTP $CODE"
            exit 1
          fi
          echo "Опубликовано, код $CODE"
```

Общего адреса стенда не было, а локальный Artifactory с GitHub не виден, поэтому секреты не заполняла и прогон на GitHub не запускала как проверку публикации.

Запуск publish.sh на своём ноутбуке зависит от локальных файлов, локального пароля и того, что стенд уже поднят. GitHub Actions берёт чистый checkout, одну и ту же машину ubuntu-latest и секреты из настроек репозитория. Поэтому меньше шансов на ситуацию «у меня работало»: шаги записаны в файле и повторяются на каждый push.


## Итог


Задания pro1–pro10 сделаны на том же стенде. В репозитории лежат cleanup.sh, publish.sh, deploy.sh, pipeline.sh и workflow publish.yml. Пароль в эти файлы не записан. Как поднять стенд, написано в README, ход работы по второму заданию — в REPORT-HW2.md.
