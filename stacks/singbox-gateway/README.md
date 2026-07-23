# singbox-gateway — шлюз обхода на коробке

Ядро «Форпоста». sing-box-lx в TUN-режиме на Mac mini: решает direct/proxied по ruleset
(`geosite:ru-blocked` → exit, остальное → напрямую) и держит туннель к exit. Раздаёт обход
«прокси-сети» LAN (см. [network.md](../../docs/network.md)). Разворачивается по
[рунбуку 02](../../docs/runbooks/02-proxy-gateway.md).

Ядро — форк **[sing-box-lx](https://github.com/Leadaxe/sing-box-lx)** (sing-box + `xhttp` +
AmneziaWG), собирается из исходников на пиннутом теге — см. [ADR-0007](../../docs/decisions/0007-gateway-core-singbox-lx-fork.md).
Готового образа нет; «обновить ядро» = поднять `LX_TAG` и пересобрать образ.

## Файлы

- `Dockerfile` — сборка sing-box-lx из исходников (пиннутый `LX_TAG`). Безопасен для git.
- `compose.yaml` — контейнер (host-сеть, `NET_ADMIN`, `/dev/net/tun`), `build:` из Dockerfile. Безопасен для git.
- `config.json.example` — шаблон конфига с плейсхолдером `__EXIT_OUTBOUND__`.
- `.env.example` — секреты (Hy2-пароль / подписка / готовый outbound). Копируется в `.env` (в `.gitignore`).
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
- **`subscription`** — вставить готовый outbound (с `"tag":"exit"`) в `OUTBOUND_JSON` в `./.env`.
  Поддержаны любые протоколы ядра, включая VLESS/Reality поверх **xhttp** («VK»-маскировка) и
  AmneziaWG. Разбор `vless://`-ссылки в outbound переедет в веб-панель (роадмап); маппинг полей
  ссылки — в `.env.example`.

## Логика маршрутизации

- `local-in` (127.0.0.1:1080, mixed) — **всегда через exit**: для healthcheck и ручного теста
  (`curl -x socks5h://127.0.0.1:1080 https://api.ipify.org` → должен вернуть IP exit).
- `tproxy-in` (0.0.0.0:7895) — трафик «прокси-сети», заворачивается плюмингом
  [`scripts/gateway-tproxy.sh`](../../scripts/gateway-tproxy.sh): приватные сети → direct;
  `geosite:ru-blocked` → exit; **только транзит, не свой трафик коробки** (см.
  [ADR-0008](../../docs/decisions/0008-lan-capture-via-tproxy-not-tun.md)).
- `final: direct` — неизвестное идёт напрямую (fail-open: упал exit — соединения не виснут).

## Проверка

```sh
docker compose ps            # healthy
docker compose logs --tail=50
curl -x socks5h://127.0.0.1:1080 https://api.ipify.org   # IP exit
```

## Статус (коробка №1, 23.07.2026)

Проверено вживую на `v1.14.0-lx.15` на **двух протоколах**: VLESS/Reality/xhttp → немецкий
exit, AmneziaWG (endpoint) → финский exit. Переключение — сменой выхода в `./.env`
(`ENDPOINT_JSON` в приоритете над `OUTBOUND_JSON`). Конфиг доведён под sing-box 1.14
(типизированный DNS, `default_domain_resolver`, актуальный URL rule-set, `download_detour: direct`). Квирки — в [рунбуке 02](../../docs/runbooks/02-proxy-gateway.md).

Открыто (рунбук 04): TUN `auto_route` сейчас перехватывает и собственный трафик коробки
(прямой TCP коробки виснет). Раздачу в LAN и капчур только форвардируемого трафика
(tproxy / route-правила) финалим там. До этого шлюз держим опущенным (`docker compose down`).
