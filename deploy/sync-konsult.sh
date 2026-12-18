#!/bin/sh
# Автовыкладка страницы записи на консультацию на сайт.
# Скачивает папку site/ из публичного репозитория RealtyMSK/konsultaciya (ветка main)
# и копирует её в папку сайта, только если на GitHub появилась новая версия.
#
# Запуск:  sync-konsult.sh /var/www/naprostore/konsult
# Cron:    */5 * * * * /opt/konsult/sync-konsult.sh /var/www/naprostore/konsult >> /var/log/konsult-sync.log 2>&1
#
# Нужны только curl и tar. Ключи и пароли не нужны: репозиторий публичный.
# Файлы, которых нет в site/ (например обработчик заявок), скрипт не трогает и не удаляет.
set -eu

DEST="${1:?Укажите папку сайта, например /var/www/naprostore/konsult}"
REPO="RealtyMSK/konsultaciya"
BRANCH="main"
STATE="${KONSULT_STATE:-/var/tmp/konsult-deployed-sha}"

SHA=$(curl -fsS --max-time 20 -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$REPO/commits/$BRANCH")
case "$SHA" in *[!0-9a-f]*|'') echo "$(date '+%F %T') не удалось узнать версию: $SHA"; exit 1;; esac
[ -f "$STATE" ] && [ "$(cat "$STATE")" = "$SHA" ] && exit 0

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
curl -fsSL --max-time 60 "https://codeload.github.com/$REPO/tar.gz/$SHA" | tar -xz -C "$TMP"
SRC=$(find "$TMP" -mindepth 1 -maxdepth 1 -type d | head -n 1)/site
[ -s "$SRC/index.html" ] || { echo "$(date '+%F %T') в версии $SHA нет site/index.html — пропускаю"; exit 1; }

mkdir -p "$DEST"
# Сначала картинки и прочее, index.html — последним и атомарно
for f in "$SRC"/* "$SRC"/.[!.]*; do
  [ -e "$f" ] || continue
  [ "$(basename "$f")" = "index.html" ] && continue
  cp -R "$f" "$DEST/"
done
cp "$SRC/index.html" "$DEST/.index.html.new" && mv -f "$DEST/.index.html.new" "$DEST/index.html"

echo "$SHA" > "$STATE"
echo "$(date '+%F %T') выложена версия $SHA"
