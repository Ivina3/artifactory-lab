# Отчёт по лабораторной работе

**Artifactory: хранение артефактов. Домашнее задание 1**

Выполнила: Краскова Евангелина

## Введение

Домашнее задание 1 – базовый уровень, задания 1–15. Стенд поднят из docker-compose.yml репозитория задания: Artifactory OSS и PostgreSQL 16. Все команды выполнялись в клоне репозитория https://github.com/Ivina3/artifactory-lab, выводы ниже скопированы из терминала в момент выполнения. Время в ответах сервера указано в UTC.

Пароль администратора после задания 3 я не вписывала в скрипты: шаблон предлагает вписать его вместо пропуска в скрипте, а я задала пароль в переменной окружения ARTIFACTORY_PASSWORD, поэтому в командах стоит $ARTIFACTORY_PASSWORD, а в репозиторий пароль не попал. Строки прогресса curl (% Total ...) – обычная статистика curl, когда тело ответа пишется в файл; сами ответы сервера ниже приведены полностью.

## Задание 1. Запуск стенда

Запустила стенд командой docker compose up -d и проверила состояние контейнеров. Сразу после запуска postgres уже healthy, а artifactory ещё стартует (health: starting).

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
NAME                   IMAGE                                                   COMMAND                  SERVICE       CREATED         STATUS                                     PORTS
artifactory            releases-docker.jfrog.io/jfrog/artifactory-oss:latest   "/usr/local/bin/fips…"   artifactory   6 seconds ago   Up Less than a second (health: starting)   0.0.0.0:8081-8082->8081-8082/tcp, [::]:8081-8082->8081-8082/tcp
artifactory-postgres   postgres:16-alpine                                      "docker-entrypoint.s…"   postgres      6 seconds ago   Up 5 seconds (healthy)                     5432/tcp
```
## Задание 2. Проверка здоровья

Artifactory стартует несколько минут, поэтому опрашивала health-эндпоинт раз в 30 секунд, пока не пришёл код 200: сначала 000 (порт ещё не слушает), потом 503 (сервисы поднимаются), затем 200.

```
$ until code=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8082/router/api/v1/system/health); echo "$(date +%H:%M:%S) $code"; [ "$code" = "200" ]; do sleep 30; done
11:11:40 000
11:12:10 000
11:12:40 503
11:13:10 200
```
Ответ health целиком: router и все сервисы в состоянии HEALTHY.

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
Интерфейс отвечает кодом 200, ping возвращает OK, оба контейнера healthy:

```
$ curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8082/ui/
200
$ curl -s http://localhost:8081/artifactory/api/system/ping; echo
OK
$ docker compose ps
NAME                   IMAGE                                                   COMMAND                  SERVICE       CREATED         STATUS                   PORTS
artifactory            releases-docker.jfrog.io/jfrog/artifactory-oss:latest   "/usr/local/bin/fips…"   artifactory   3 minutes ago   Up 3 minutes (healthy)   0.0.0.0:8081-8082->8081-8082/tcp, [::]:8081-8082->8081-8082/tcp
artifactory-postgres   postgres:16-alpine                                      "docker-entrypoint.s…"   postgres      3 minutes ago   Up 3 minutes (healthy)   5432/tcp
```
## Задание 3. Вход в интерфейс и смена пароля

Открыла http://localhost:8082, вошла под admin / password. Мастер первичной настройки попросил новый пароль администратора, остальные шаги (Base URL, прокси, репозитории) пропустила через Skip и нажала Finish. После мастера открылся главный экран: слева меню, сверху переключение Platform / Administration (рисунок 1).

![Рисунок 1](screenshots/03-main.png)

Рисунок 1 – Главный экран Artifactory после мастера первичной настройки

Проверила из терминала, что старый пароль больше не подходит, а новый работает. Первый запрос с новым паролем получил 403: Artifactory на несколько секунд блокирует вход после неудачной попытки (это защита от перебора). Через несколько секунд тот же запрос прошёл:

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

Administration → Repositories → Create a Repository → Local, тип пакетов Generic, Repository Key myapp-local, кнопка Create Local Repository. В списке появилась строка myapp-local рядом со встроенным example-repo-local (рисунок 2). Список на рисунке снят уже после загрузок из следующих заданий, поэтому у myapp-local заполнено Last Activity.

![Рисунок 2](screenshots/04-repos.png)

Рисунок 2 – Список репозиториев с myapp-local (Local, Generic)

## Задание 5. Список репозиториев через API

Запрос списка репозиториев: в ответе есть блок myapp-local с type LOCAL и packageType Generic.

```
$ curl -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/repositories; echo
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   364    0   364    0     0  20048      0 --:--:-- --:--:-- --:--:-- 20222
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
Необязательный шаг 3: создание репозитория через API в бесплатной версии запрещено, сервер отвечает 400 «This REST API is available only in Artifactory Pro». Значит, репозитории в OSS создаются только через интерфейс, а с файлами можно работать через API.

```
$ curl -u admin:$ARTIFACTORY_PASSWORD -X PUT -H "Content-Type: application/json" -d '{"rclass": "local", "packageType": "generic"}' http://localhost:8081/artifactory/api/repositories/test-api-local; echo
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   312    0   267  100    45   6253   1053 --:--:-- --:--:-- --:--:--  7255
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

Создала каталог myapp с main.py и VERSION и упаковала его в архив:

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
Содержимое архива – ./main.py и ./VERSION:

```
$ tar -tzf myapp-1.0.0.tar.gz
./
./VERSION
./main.py
```
Сразу посчитала sha256 архива, чтобы потом сравнить с суммой на сервере:

```
$ sha256sum myapp-1.0.0.tar.gz
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd  myapp-1.0.0.tar.gz
```
## Задание 7. Загрузка артефакта

Скопировала архив в task07-upload. В upload.sh вместо пароля, который шаблон предлагает вписать в скрипт, пароль берётся из переменной окружения; если её забыть, скрипт сразу останавливается с понятной ошибкой, а не отправляет пустой пароль:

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
Запуск скрипта. Сервер вернул JSON с путём /myapp/1.0.0/myapp-1.0.0.tar.gz, размером 209 байт и тремя контрольными суммами; sha256 совпал с посчитанным в задании 6:

```
$ ./upload.sh; echo
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   916    0   707  100   209   4066   1202 --:--:-- --:--:-- --:--:--  5294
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

Platform → Artifactory → Artifacts, дерево myapp-local → myapp → 1.0.0 → myapp-1.0.0.tar.gz. На панели файла видно: Deployed By admin, 209 bytes, время загрузки и блок Checksums (рисунок 3). SHA-256 в интерфейсе a8f87a00…f50d3fd совпадает с полем checksums.sha256 из ответа в задании 7.

![Рисунок 3](screenshots/08-checksums.png)

Рисунок 3 – Панель файла myapp-1.0.0.tar.gz с контрольными суммами

## Задание 9. Скачивание артефакта

Скачала файл тем же URL, по которому загружала (GET вместо PUT):

```
$ curl -u admin:$ARTIFACTORY_PASSWORD -O http://localhost:8081/artifactory/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   209  100   209    0     0   2135      0 --:--:-- --:--:-- --:--:--  2154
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

Сумма скачанного файла и сумма, которую хранит Artifactory, совпадают посимвольно (в JSON поле sha256 есть в checksums и в originalChecksums, поэтому две строки):

```
$ shasum -a 256 myapp-1.0.0.tar.gz
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd  myapp-1.0.0.tar.gz
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | grep sha256
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
    "sha256" : "a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd"
```
Эксперимент: дописала в файл мусор – размер вырос с 209 до 233 байт, сумма стала совсем другой. После этого удалила испорченный файл, скачала заново, и сумма снова совпала с серверной:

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

Изменила main.py и VERSION, собрала myapp-1.0.1.tar.gz и опубликовала в папку 1.0.1:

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
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   929    0   707  100   222  25621   8045 --:--:-- --:--:-- --:--:-- 34407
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
В дереве myapp теперь две папки, 1.0.0 и 1.0.1 (рисунок 4). SHA-256 версии 1.0.1 (f28302b4…c3e891) отличается от 1.0.0 (a8f87a00…f50d3fd), потому что содержимое разное.

![Рисунок 4](screenshots/11-versions.png)

Рисунок 4 – Дерево myapp-local/myapp с версиями 1.0.0 и 1.0.1

## Задание 12. Информация о файле

«Паспорт» файла через storage API: size 209, createdBy admin, created, три контрольные суммы и downloadUri.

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
Тот же эндпоинт для папки возвращает children – версии 1.0.0 и 1.0.1:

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

В info.sh вписала поле sha256 в grep, пароль берётся из переменной окружения. Готовая строка конвейера:

```
curl -s -u admin:$PASSWORD \
  http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz \
  | grep "sha256" | cut -d'"' -f4 | sort -u
```
Запуск – на экране только значение sha256:

```
$ ./info.sh
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
```
Без sort -u строка выводится дважды (checksums и originalChecksums), а через jq поле достаётся напрямую:

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | grep "sha256" | cut -d'"' -f4
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.0/myapp-1.0.0.tar.gz | jq -r .checksums.sha256
a8f87a003189a01975a94749bb009463c9c6d6b5c8a894cf038eacac9f50d3fd
```
## Задание 14. Загрузка с проверкой суммы

Посчитала сумму архива 1.0.1 и вписала её в SUM в checked-upload.sh:

```
$ shasum -a 256 myapp-1.0.1.tar.gz
f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891  myapp-1.0.1.tar.gz
$ grep -n "SUM=" checked-upload.sh
6:SUM="f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
```
Загрузка с верной суммой – HTTP-код 201, файл принят:

```
$ ./checked-upload.sh
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   953    0   731  100   222  37489  11385 --:--:-- --:--:-- --:--:-- 50157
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
Заменила сумму на 0000 и запустила снова – HTTP-код 409, сервер отклонил файл: сумма из заголовка (original='0000') не совпала с посчитанной (actual='f28302b4…'):

```
$ sed -i 's/^SUM=.*/SUM="0000"/' checked-upload.sh && grep -n "SUM=" checked-upload.sh
6:SUM="0000"
$ ./checked-upload.sh
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100   770    0   548  100   222   8975   3636 --:--:-- --:--:-- --:--:-- 12622
{
  "errors" : [ {
    "status" : 409,
    "message" : "Checksum policy 'LocalRepoChecksumPolicy: CLIENT' rejected the artifact 'myapp-local:myapp/1.0.1-checked/myapp-1.0.1.tar.gz'. Checksums info: ChecksumsInfo{checksums={SHA-1=ChecksumInfo{type=SHA-1, original='null', actual='2d9e25514a00825d24b0b5df640f12b5e8a051d7'}, MD5=ChecksumInfo{type=MD5, original='null', actual='cb32e8612279c62a8ef2dae296221bec'}, SHA-256=ChecksumInfo{type=SHA-256, original='0000', actual='f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891'}}}"
  } ]
}
HTTP-код: 409
```
Хранящийся файл не изменился – сумма на сервере равна хорошей сумме, а не 0000. После эксперимента вернула в скрипт верную сумму:

```
$ curl -s -u admin:$ARTIFACTORY_PASSWORD http://localhost:8081/artifactory/api/storage/myapp-local/myapp/1.0.1-checked/myapp-1.0.1.tar.gz | grep sha256 | sort -u
    "sha256" : "f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
$ git checkout checked-upload.sh && grep -n "SUM=" checked-upload.sh
Updated 1 path from the index
6:SUM="f28302b4bb3c6c25a3916274652879e5ae2f0f7a784b18c050d6a4c436c3e891"
```
## Задание 15. Поиск через AQL

Поиск всех файлов myapp* в myapp-local нашёл три файла: 1.0.0, 1.0.1 и 1.0.1-checked из задания 14.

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
Итоговый запрос с условием по пути – ровно один файл myapp/1.0.0/myapp-1.0.0.tar.gz:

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

Все 15 базовых заданий выполнены на работающем стенде. Изменения в репозитории: upload.sh, info.sh и checked-upload.sh берут пароль из переменной ARTIFACTORY_PASSWORD, в info.sh вписано поле sha256, в checked-upload.sh – сумма архива myapp-1.0.1.tar.gz. В README описаны запуск стенда и эти скрипты, ход работы записан в REPORT.md. Собранные архивы и каталог myapp в git не попадают (они в .gitignore).
