# fileshare — простая файлошара по LAN (опц.)

Опциональный Samba-шар для «Форпоста». Только LAN, без наружу.

## Развёртывание

```sh
cp .env.example .env      # задать SMB_USER / SMB_PASSWORD (сильный)
docker compose up -d
```

Доступ:
- Windows: `\\BOX_IP\share`
- macOS: `smb://BOX_IP` (Finder → Go → Connect to Server)
- Linux: `smb://BOX_IP/share`

Данные — в `./data` (в `.gitignore`). Образ `dperson/samba` — стартовая точка; при желании
заменить на `ghcr.io/servercontainers/samba`. Права/шары правятся в `command:` compose-файла.

## Черновик

Синтаксис `-s "share;..."` и права проверить на реальной коробке; для нескольких шар/юзеров —
расширить `command`.
