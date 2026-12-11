#!/bin/bash
# Copia o que importa do Immich pra um HD externo.
# Não copia miniaturas nem vídeos convertidos, porque o Immich gera de novo.
#
# Uso (dentro do Ubuntu):
#   bash backup.sh /mnt/e/backup-immich
#
# /mnt/e é o HD E: do Windows. Aqui a ponte lenta não atrapalha, porque é uma
# cópia de vez em quando, não o uso do dia a dia.

set -euo pipefail

ORIGEM="$HOME/immich-app"
DESTINO="${1:?diga a pasta de destino, por exemplo: bash backup.sh /mnt/e/backup-immich}"

if [ ! -f "$ORIGEM/.env" ]; then
    echo "não achei $ORIGEM/.env. O Immich está em outra pasta?" >&2
    exit 1
fi

if ! command -v rsync >/dev/null; then
    echo "o rsync não está instalado. Instale com: sudo apt install rsync" >&2
    exit 1
fi

# destino no mesmo disco do Immich (ou HD desligado) encheria o disco do Linux
PAI="$DESTINO"
while [ ! -d "$PAI" ]; do PAI="$(dirname "$PAI")"; done
if [ "$(stat -c %d "$PAI")" = "$(stat -c %d "$ORIGEM")" ]; then
    echo "o destino $DESTINO está no mesmo disco do Immich, ou o HD não está ligado." >&2
    echo "Backup no mesmo disco não protege nada. Confira se o HD está conectado." >&2
    exit 1
fi

mkdir -p "$DESTINO"

echo "copiando fotos, vídeos e cópias do banco..."
rsync -a --info=progress2 \
    --exclude '/thumbs/' \
    --exclude '/encoded-video/' \
    "$ORIGEM/library/" "$DESTINO/library/"

echo "copiando configuração..."
cp "$ORIGEM/.env" "$ORIGEM/docker-compose.yml" "$DESTINO/"

echo "pronto. Guarde esse HD num lugar seguro: o .env tem a senha do banco."
