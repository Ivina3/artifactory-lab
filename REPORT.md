# Отчёт по лабораторной работе

**Artifactory: хранение артефактов. Домашнее задание 1**

Выполнила: Краскова Евангелина

## Введение

В этой работе поднимается локальный стенд JFrog Artifactory и на нём проходит базовый цикл хранения артефакта: от запуска сервиса и создания репозитория до публикации архива, проверки контрольной суммы и поиска файла. Стенд собран из docker-compose.yml и состоит из Artifactory OSS и PostgreSQL 16. Репозиторий с заданиями: https://github.com/Ivina3/artifactory-lab.

Ниже по заданиям 1–15 приведены команды и результаты: состояние контейнеров, health-проверка, вход в интерфейс, репозиторий myapp-local, архивы myapp версий 1.0.0 и 1.0.1, сверка sha256 и итоговый запрос AQL. Время в ответах сервера указано по UTC. Пароль администратора после первой смены в скрипты не записан, в командах он берётся из переменной ARTIFACTORY_PASSWORD. Строки прогресса curl в выводе не показаны.

## Задание 1. Запуск стенда

Запустила стенд через docker compose up -d. Postgres уже healthy, а artifactory ещё поднимается. В docker-compose.yml база задана переменными JF_SHARED_DATABASE_*: postgresql, драйвер org.postgresql.Driver, адрес jdbc:postgresql://postgres:5432/artifactory. Сам artifactory стартует только после того, как postgres станет healthy.

```
$ ls docker-compose.yml
docker-compose.yml
$ docker compose up -d
 Network artifactory-lab_default Creating 
 Volume artifactory-lab_postgres_data Creating 
 Volume artifactory-lab_artifactory_data Creating 
 Volume artifactory-lab_postgres_data Created 
 Volume artifactory-lab_artifactory_data Created 
 Network artifactory-lab_default Created 
 Container artifactory-postgres Creating 
 Container artifactory-postgres Created 
 Container artifactory Creating 
 Container artifactory Created 
 Container artifactory-postgres Starting 
 Container artifactory-postgres Started 
 Container artifactory-postgres Waiting 
 Container artifactory-postgres Healthy 
 Container artifactory Starting 
 Container artifactory Started 
$ docker compose ps
NAME / IMAGE / STATUS
artifactory
  releases-docker.jfrog.io/jfrog/artifactory-oss:latest
  Up Less than a second (health: starting)
artifactory-postgres
  postgres:16-alpine
  Up 5 seconds (healthy)
(вывод сокращён до нужных столбцов)
```
## Задание 2. Проверка здоровья

Artifactory поднимается несколько минут, поэтому health я проверяла раз в 30 секунд: сначала 000, потом 503, потом 200. В docker-compose.yml у postgres healthcheck вызывает pg_isready -U artifactory -d artifactory каждые 5 секунд, а у artifactory curl -f на http://localhost:8082/router/api/v1/system/health каждые 15 секунд, до 40 попыток.

```
$ until code=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8082/router/api/v1/system/health); echo "$(date +%H:%M:%S) $code"; [ "$code" = "200" ]; do sleep 30; done
11:11:40 000
11:12:10 000
11:12:40 503
11:13:10 200
```
Полный ответ health: router и все сервисы HEALTHY.

```
$ curl -s http://localhost:8082/router/api/v1/system/health | jq .
{
  "router": {
    "node_id": "5131741e9d44",
    "state": "HEALTHY",
    "message": "OK",
    "required_service_types": [
      "jfrt",
      "jfac",
      "jfmd",
      "jffe",
      "jfob",
      "jfcfg",
      "jfevt",
      "jftpl",
      "jfbus"
    ]
  },
  "services": [
    {
      "service_id": "jfac@01mac4vabkc3kb0eakvt500scd",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfbus@01mac4v2bh8xcv0hr3xh2605ft",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfcfg@01mac4vabkc3kb0eakvt500scd",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfevt@01mac4vabkc3kb0eakvt500scd",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jffe@01mac4vabkc3kb0eakvt500scd",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfmd@01mac4v8hqphwwzaparqt7emzf",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfob@01mac4v2bh8xcv0hr3xh2605ft",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jfrt@01mac4vghf313f051h22qb13me",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    },
    {
      "service_id": "jftpl@0000",
      "node_id": "5131741e9d44",
      "state": "HEALTHY",
      "message": "OK"
    }
  ]
}
```
UI отвечает 200, ping возвращает OK, оба контейнера healthy:

```
$ curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8082/ui/
200
$ curl -s http://localhost:8081/artifactory/api/system/ping; echo
OK
$ docker compose ps
NAME / IMAGE / STATUS
artifactory
  releases-docker.jfrog.io/jfrog/artifactory-oss:latest
  Up 3 minutes (healthy)
artifactory-postgres
  postgres:16-alpine
  Up 3 minutes (healthy)
(вывод сокращён до нужных столбцов)
```
## Задание 3. Вход в интерфейс и смена пароля

Зашла на http://localhost:8082 под admin / password. Мастер попросил новый пароль, а Base URL, прокси и репозитории я пропустила через Skip и нажала Finish. Открылся главный экран, сверху Platform / Administration (рисунок 1).

![Рисунок 1](screenshots/03-main.png)

Рисунок 1 – Главный экран Artifactory после мастера первичной настройки

Старый пароль больше не пускает, новый работает. Сразу после неудачного входа новый пароль на пару секунд тоже получил 403, потом тот же запрос прошёл:

```
$ curl -s -o /dev/null -w "%{http_code}\n" -u admin:password http://localhost:8081/artifactory/api/repositories
401
$ curl -s -o /dev/null -w "%{http_code}\n" -u admin:"$ARTIFACTORY_PASSWORD" http://localhost:8081/artifactory/api/repositories
403
$ curl -s -u admin:"$ARTIFACTORY_PASSWORD" http://localhost:8081/artifactory/api/repositories; echo
[ {
  "key" : "example-repo-local",
  "description" : "Example artifactory repository",
  "type" : "LOCAL",
  "url" : "http://localhost:8081/artifactory/example-repo-local",
  "packageType" : "Generic"
} ]
$ curl -s -o /dev/null -w "%{http_code}\n" -u admin:"$ARTIFACTORY_PASSWORD" http://localhost:8081/artifactory/api/repositories
200
```
## Задание 4. Создание репозитория в интерфейсе

Создала репозиторий через Administration / Repositories / Create a Repository / Local: ключ myapp-local, тип Generic. В списке он появился рядом с example-repo-local (рисунок 2). Скриншот сделан уже после загрузок, поэтому у myapp-local заполнен Last Activity.

![Рисунок 2](screenshots/04-repos.png)

Рисунок 2 – Список репозиториев с myapp-local (Local, Generic)

## Задание 5. Список репозиториев через API

В списке репозиториев через API есть myapp-local, type LOCAL и packageType Generic.

```
$ curl -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/repositories; echo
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
Попробовала создать репозиторий через API, сервер ответил 400: этот REST API есть только в Artifactory Pro. В OSS репозитории создаются в интерфейсе, а с файлами можно работать через API.

```
$ curl -u admin:$ARTIFACTORY_PASSWORD -X PUT -H "Content-Type: application/json" -d '{"rclass": "local", "packageType": "generic"}' http://localhost:8081/artifactory/api/repositories/test-api-local; echo
{
  "errors" : [ {
    "status" : 400,
    "message" : "This REST API is available only in Artifactory Pro (see: jfrog.com/artifactory/features). If you are already running Artifactory Pro please make sure your server is activated with a valid license key.\n"
  } ]
}
$ curl -s -o /dev/null -w "%{http_code}\n" -u admin:$ARTIFACTORY_PASSWORD -X PUT -H "Content-Type: application/json" -d '{"rclass": "local", "packageType": "generic"}' http://localhost:8081/artifactory/api/repositories/test-api-local
400
```
## Задание 6. Сборка приложения

Собрала каталог myapp с main.py и VERSION и упаковала в архив:

```
$ mkdir myapp
$ echo "print('hello from myapp')" > myapp/main.py
$ echo "1.0.0" > myapp/VERSION
$ ls -la myapp && cat myapp/main.py myapp/VERSION
total 16
drwxr-xr-x 2 ubuntu ubuntu 4096 Dec 21 11:22 .
drwxr-xr-x 3 ubuntu ubuntu 4096 Dec 21 11:22 ..
-rw-r--r-- 1 ubuntu ubuntu   26 Dec 21 11:22 main.py
-rw-r--r-- 1 ubuntu ubuntu    6 Dec 21 11:22 VERSION
print('hello from myapp')
1.0.0
$ tar -czf myapp-1.0.0.tar.gz -C myapp .
$ ls -la myapp-1.0.0.tar.gz
-rw-r--r-- 1 ubuntu ubuntu 209 Dec 21 11:22 myapp-1.0.0.tar.gz
```
В архиве ./main.py и ./VERSION:

```
$ tar -tzf myapp-1.0.0.tar.gz
./
./VERSION
./main.py
```
Сразу посчитала sha256, чтобы потом сравнить с сервером:

```
$ sha256sum myapp-1.0.0.tar.gz
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd  myapp-1.0.0.tar.gz
```
## Задание 7. Загрузка артефакта

Скопировала архив в task07-upload. В upload.sh пароль берётся из ARTIFACTORY_PASSWORD: если переменную не задать, скрипт останавливается и пустой пароль не отправляет.

```
$ cat upload.sh
#!/usr/bin/env bash
# upload.sh — публикация готового архива в Artifactory
# Пароль администратора не храню в файле, он берётся из переменной окружения:
#   export ARTIFACTORY_PASSWORD='пароль из задания 3'
PASSWORD="${ARTIFACTORY_PASSWORD:?задайте переменную ARTIFACTORY_PASSWORD}"
VERSION="1.0.0"

curl -u admin:$PASSWORD -T myapp-$VERSION.tar.gz \
  http://localhost:8081/artifactory/myapp-local/myapp/$VERSION/myapp-$VERSION.tar.gz
$ env -u ARTIFACTORY_PASSWORD ./upload.sh
./upload.sh: line 5: ARTIFACTORY_PASSWORD: задайте переменную ARTIFACTORY_PASSWORD
```
Скрипт отработал, сервер вернул путь, размер 209 байт и суммы. sha256 тот же, что в задании 6:

```
$ ./upload.sh; echo
{
  "repo" : "myapp-local",
  "path" : "/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "created" : "2026-12-21T11:22:46.113Z",
  "createdBy" : "admin",
  "downloadUri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "mimeType" : "application/x-gzip",
  "size" : "209",
  "checksums" : {
    "sha1" : "62ec28c0387675db8619abd8fee3f28eaa15db18",
    "md5" : "185179bdc0b7f9be4e6d25234e0a8eb1",
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
  },
  "originalChecksums" : {
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
  },
  "uri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz"
}
```
## Задание 8. Артефакт в интерфейсе

В Platform / Artifactory / Artifacts открыла myapp-local / myapp / 1.0.0 / myapp-1.0.0.tar.gz. На панели видно admin, 209 bytes и Checksums (рисунок 3). SHA-256 совпадает с ответом из задания 7.

![Рисунок 3](screenshots/08-checksums.png)

Рисунок 3 – Панель файла myapp-1.0.0.tar.gz с контрольными суммами

## Задание 9. Скачивание артефакта

Скачала файл тем же адресом, только GET вместо PUT:

```
$ curl -u admin:$ARTIFACTORY_PASSWORD -O http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
$ ls -la myapp-1.0.0.tar.gz
-rw-r--r-- 1 ubuntu ubuntu 209 Dec 21 11:23 myapp-1.0.0.tar.gz
```
Внутри те же два файла:

```
$ tar -tzf myapp-1.0.0.tar.gz
./
./VERSION
./main.py
```
## Задание 10. Проверка контрольной суммы

Сумма скачанного файла и сумма из Artifactory совпали. В ответе sha256 встречается дважды, в checksums и в originalChecksums:

```
$ shasum -a 256 myapp-1.0.0.tar.gz
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd  myapp-1.0.0.tar.gz
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | grep sha256
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
```
Потом дописала в файл мусор: размер стал 233 байта, сумма другая. Файл удалила, скачала заново, и сумма снова совпала:

```
$ echo "кусок мусора" >> myapp-1.0.0.tar.gz
$ shasum -a 256 myapp-1.0.0.tar.gz
b7e131da854158781eada21f243f049b40e9005c91afb734dcb77045e563d3dd  myapp-1.0.0.tar.gz
$ ls -la myapp-1.0.0.tar.gz
-rw-r--r-- 1 ubuntu ubuntu 233 Dec 21 11:23 myapp-1.0.0.tar.gz
$ rm myapp-1.0.0.tar.gz
$ curl -s -u admin:$ARTIFACTORY_PASSWORD -O http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
$ shasum -a 256 myapp-1.0.0.tar.gz
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd  myapp-1.0.0.tar.gz
```
## Задание 11. Новая версия

Поменяла main.py и VERSION, собрала myapp-1.0.1.tar.gz и загрузила в папку 1.0.1:

```
$ echo "print('hello from myapp v1.0.1')" > myapp/main.py
$ echo "1.0.1" > myapp/VERSION
$ tar -czf myapp-1.0.1.tar.gz -C myapp .
$ ls -la myapp-1.0.1.tar.gz && tar -tzf myapp-1.0.1.tar.gz && sha256sum myapp-1.0.1.tar.gz
-rw-r--r-- 1 ubuntu ubuntu 222 Dec 21 11:23 myapp-1.0.1.tar.gz
./
./VERSION
./main.py
f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891  myapp-1.0.1.tar.gz
$ curl -u admin:$ARTIFACTORY_PASSWORD -T myapp-1.0.1.tar.gz http://localhost:8081/artifactory/myapp-local/myapp/1.0.1/myapp-1.0.1.tar.gz; echo
{
  "repo" : "myapp-local",
  "path" : "/myapp/1.0.1/myapp-1.0.1.tar.gz",
  "created" : "2026-12-21T11:23:39.133Z",
  "createdBy" : "admin",
  "downloadUri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.1/myapp-1.0.1.tar.gz",
  "mimeType" : "application/x-gzip",
  "size" : "222",
  "checksums" : {
    "sha1" : "2d9e25514a00825d24b0b5df640f12b5e8a051d7",
    "md5" : "cb32e8612279c62a8ef2dae296221bec",
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
  },
  "originalChecksums" : {
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
  },
  "uri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.1/myapp-1.0.1.tar.gz"
}
```
В дереве теперь 1.0.0 и 1.0.1 (рисунок 4). Суммы разные, потому что файлы разные.

![Рисунок 4](screenshots/11-versions.png)

Рисунок 4 – Дерево myapp-local/myapp с версиями 1.0.0 и 1.0.1

## Задание 12. Информация о файле

Через storage API запросила паспорт файла: размер, кто загрузил, время, суммы и downloadUri.

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz; echo
{
  "repo" : "myapp-local",
  "path" : "/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "created" : "2026-12-21T11:22:46.113Z",
  "createdBy" : "admin",
  "lastModified" : "2026-12-21T11:22:46.113Z",
  "modifiedBy" : "admin",
  "lastUpdated" : "2026-12-21T11:22:46.173Z",
  "downloadUri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz",
  "mimeType" : "application/x-gzip",
  "size" : "209",
  "checksums" : {
    "sha1" : "62ec28c0387675db8619abd8fee3f28eaa15db18",
    "md5" : "185179bdc0b7f9be4e6d25234e0a8eb1",
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
  },
  "originalChecksums" : {
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
  },
  "uri" : "http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz"
}
```
Для папки myapp тот же запрос вернул children: 1.0.0 и 1.0.1.

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/; echo
{
  "repo" : "myapp-local",
  "path" : "/myapp",
  "created" : "2026-12-21T11:22:46.157Z",
  "createdBy" : "admin",
  "lastModified" : "2026-12-21T11:22:46.157Z",
  "modifiedBy" : "admin",
  "lastUpdated" : "2026-12-21T11:22:46.157Z",
  "children" : [ {
    "uri" : "/1.0.0",
    "folder" : true
  }, {
    "uri" : "/1.0.1",
    "folder" : true
  } ],
  "uri" : "http://localhost:8081/artifactory/api/storage/myapp-local/myapp"
}
```
## Задание 13. Конвейер: только sha256

В info.sh в grep вписала sha256, пароль берётся из переменной окружения. Конвейер такой:

```
curl -s -u admin:$PASSWORD \
  http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz \
  | grep "sha256" | cut -d'"' -f4 | sort -u
```
После запуска на экране только сумма:

```
$ ./info.sh
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
```
Без sort -u сумма печатается дважды, а через jq её можно взять напрямую:

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | grep "sha256" | cut -d'"' -f4
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | jq -r .checksums.sha256
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
```
## Задание 14. Загрузка с проверкой суммы

Посчитала сумму 1.0.1 и вписала её в SUM:

```
$ shasum -a 256 myapp-1.0.1.tar.gz
f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891  myapp-1.0.1.tar.gz
$ grep -n "SUM=" checked-upload.sh
6:SUM="f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
```
С верной суммой сервер ответил 201 и файл принял:

```
$ ./checked-upload.sh
{
  "repo" : "myapp-local",
  "path" : "/myapp/1.0.1-checked/myapp-1.0.1.tar.gz",
  "created" : "2026-12-21T11:24:43.545Z",
  "createdBy" : "admin",
  "downloadUri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz",
  "mimeType" : "application/x-gzip",
  "size" : "222",
  "checksums" : {
    "sha1" : "2d9e25514a00825d24b0b5df640f12b5e8a051d7",
    "md5" : "cb32e8612279c62a8ef2dae296221bec",
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
  },
  "originalChecksums" : {
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
  },
  "uri" : "http://localhost:8081/artifactory/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz"
}
HTTP-код: 201
```
Поставила сумму 0000 и запустила снова: сервер ответил 409 и файл не принял.

```
$ sed -i 's/^SUM=.*/SUM="0000"/' checked-upload.sh && grep -n "SUM=" checked-upload.sh
6:SUM="0000"
$ ./checked-upload.sh
{
  "errors" : [ {
    "status" : 409,
    "message" : "Checksum policy 'LocalRepoChecksumPolicy: CLIENT' rejected the artifact 'myapp-local:myapp/1.0.1-checked/myapp-1.0.1.tar.gz'. Checksums info: ChecksumsInfo{checksums={SHA-1=ChecksumInfo{type=SHA-1, original='null', actual='2d9e25514a00825d24b0b5df640f12b5e8a051d7'}, MD5=ChecksumInfo{type=MD5, original='null', actual='cb32e8612279c62a8ef2dae296221bec'}, SHA-256=ChecksumInfo{type=SHA-256, original='0000', actual='f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891'}}}"
  } ]
}
HTTP-код: 409
```
На сервере осталась хорошая сумма, не 0000. Потом вернула в скрипт правильную сумму:

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz | grep sha256 | sort -u
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
$ git checkout checked-upload.sh && grep -n "SUM=" checked-upload.sh
Updated 1 path from the index
6:SUM="f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
```
## Задание 15. Поиск через AQL

Поиск myapp* в myapp-local нашёл три файла: 1.0.0, 1.0.1 и 1.0.1-checked.

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD -X POST -H "Content-Type: text/plain" -d 'items.find({"repo": "myapp-local", "name": {"$match": "myapp*"}})' http://localhost:8081/artifactory/api/search/aql; echo

{
"results" : [ {
  "repo" : "myapp-local",
  "path" : "myapp/1.0.0",
  "name" : "myapp-1.0.0.tar.gz",
  "type" : "file",
  "size" : 209,
  "created" : "2026-12-21T11:22:46.113Z",
  "created_by" : "admin",
  "modified" : "2026-12-21T11:22:46.113Z",
  "modified_by" : "admin",
  "updated" : "2026-12-21T11:22:46.173Z"
},{
  "repo" : "myapp-local",
  "path" : "myapp/1.0.1",
  "name" : "myapp-1.0.1.tar.gz",
  "type" : "file",
  "size" : 222,
  "created" : "2026-12-21T11:23:39.133Z",
  "created_by" : "admin",
  "modified" : "2026-12-21T11:23:39.133Z",
  "modified_by" : "admin",
  "updated" : "2026-12-21T11:23:39.142Z"
},{
  "repo" : "myapp-local",
  "path" : "myapp/1.0.1-checked",
  "name" : "myapp-1.0.1.tar.gz",
  "type" : "file",
  "size" : 222,
  "created" : "2026-12-21T11:24:43.545Z",
  "created_by" : "admin",
  "modified" : "2026-12-21T11:24:43.545Z",
  "modified_by" : "admin",
  "updated" : "2026-12-21T11:24:43.552Z"
} ],
"range" : {
  "start_pos" : 0,
  "end_pos" : 3,
  "total" : 3
}
}
```
Запрос по пути myapp/1.0.0* вернул один файл:

```
items.find({"repo": "myapp-local", "path": {"$match": "myapp/1.0.0*"}})
```
```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD -X POST -H "Content-Type: text/plain" -d 'items.find({"repo": "myapp-local", "path": {"$match": "myapp/1.0.0*"}})' http://localhost:8081/artifactory/api/search/aql; echo

{
"results" : [ {
  "repo" : "myapp-local",
  "path" : "myapp/1.0.0",
  "name" : "myapp-1.0.0.tar.gz",
  "type" : "file",
  "size" : 209,
  "created" : "2026-12-21T11:22:46.113Z",
  "created_by" : "admin",
  "modified" : "2026-12-21T11:22:46.113Z",
  "modified_by" : "admin",
  "updated" : "2026-12-21T11:22:46.173Z"
} ],
"range" : {
  "start_pos" : 0,
  "end_pos" : 1,
  "total" : 1
}
}
```
## Итог

Все 15 заданий сделала на этом стенде. В репозитории поменяла upload.sh, info.sh и checked-upload.sh: пароль берётся из ARTIFACTORY_PASSWORD, в info.sh стоит sha256, в checked-upload.sh сумма архива 1.0.1. Как поднять стенд, написала в README, ход работы в REPORT.md. Архивы и каталог myapp в git не попадают.
