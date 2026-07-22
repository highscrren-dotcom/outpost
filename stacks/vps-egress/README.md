# vps-egress — sing-box сервер на своём VPS (опц.)

Серверная часть для `EXIT_MODE=vps`: Hysteria2-сервер на твоём VPS, к которому дозванивается
шлюз коробки. Ставится **на VPS**, не на Mac mini. Полный порядок — [рунбук A](../../docs/runbooks/A-own-vps.md).

## Развёртывание (на VPS)

```sh
# положить сюда: compose.yaml, sing-box.json.example, build.sh, .env.example
cp .env.example .env                       # вписать HY2_PASSWORD
# в sing-box.json.example заменить YOUR.DOMAIN и email на свои
sh build.sh                                # рендер sing-box.json (секрет не в git)
docker compose up -d
```

Открыть на файрволе VPS: `443/udp` (Hy2) и `80/tcp` (ACME HTTP-01 challenge).

## Проверка

```sh
docker compose ps                          # sing-box healthy
docker compose logs --tail=50              # ACME без ошибок, сертификат получен
```

С коробки (после настройки шлюза, `EXIT_MODE=vps`): `curl -x socks5h://127.0.0.1:1080 https://api.ipify.org`
должен вернуть IP этого VPS.

## Черновик

Reality (xray) вторым транспортом — по образцу «Заставы», добавляется при необходимости.
Базовый Hysteria2 самодостаточен.
