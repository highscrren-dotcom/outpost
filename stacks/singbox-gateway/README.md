# singbox-gateway — шлюз обхода на коробке

Ядро «Форпоста». sing-box в TUN-режиме на Mac mini: решает direct/proxied по ruleset
(`geosite:ru-blocked` → exit, остальное → напрямую) и держит туннель к exit. Раздаёт обход
«прокси-сети» LAN (см. [network.md](../../docs/network.md)). Разворачивается по
[рунбуку 02](../../docs/runbooks/02-proxy-gateway.md).

## Файлы

- `compose.yaml` — контейнер sing-box (host-сеть, `NET_ADMIN`, `/dev/net/tun`). Безопасен для git.
- `config.json.example` — шаблон конфига с плейсхолдером `__EXIT_OUTBOUND__`.
- `.env.example` — секреты (Hy2-пароль / подписка). Копируется в `.env` (в `.gitignore`).
- `build.sh` — рендерит `config.json` из шаблона под `EXIT_MODE`. Отрендеренный файл — в `.gitignore`.

## Развёртывание

```sh
cp .env.example .env          # заполнить под свой EXIT_MODE (см. корневой .env)
sh build.sh                   # рендер config.json
docker compose up -d
```

## Два режима выхода (`EXIT_MODE` в корневом `.env`)

- **`vps`** — `build.sh` соберёт Hysteria2-outbound из `VPS_HOST`/`VPS_HY2_PORT` (корневой `.env`)
  и `VPS_HY2_PASSWORD` (`./.env`). Сервер поднимается по [рунбуку A](../../docs/runbooks/A-own-vps.md).
- **`subscription`** — *черновик*: превращение VLESS/SS-подписки в sing-box outbound зависит от
  провайдера. Пока: вставить готовый outbound (с `"tag":"exit"`) в `OUTBOUND_JSON` в `./.env`.
  Многие провайдеры отдают готовый sing-box/clash конфиг, либо используется конвертер (subconverter).

## Логика маршрутизации

- `local-in` (127.0.0.1:1080, mixed) — **всегда через exit**: для healthcheck и ручного теста
  (`curl -x socks5h://127.0.0.1:1080 https://api.ipify.org` → должен вернуть IP exit).
- `tun-in` — трафик «прокси-сети»: приватные сети и российское → direct; `geosite:ru-blocked` → exit.
- `final: direct` — неизвестное идёт напрямую (fail-open: упал exit — соединения не виснут).

## Проверка

```sh
docker compose ps            # healthy
docker compose logs --tail=50
curl -x socks5h://127.0.0.1:1080 https://api.ipify.org   # IP exit
```

## Черновик — доводится на реальной коробке

- Ключи схемы sing-box (`tun.address` vs `inet4_address`, формат rule_set) сверить с версией образа.
- URL geosite-`.srs` (runetfreedom) проверить — при недоступности взять актуальный релиз.
- Механизм «прокси-сети» на роутере (TUN auto_route vs tproxy) финалить с рунбуком 04.
