# Рунбук A — Свой VPS (опционально, EXIT_MODE=vps)

Исполняешь: **ты или агент, под подтверждение**. Риск: средний (публичный сервер).

Нужен, только если `EXIT_MODE=vps`. Поднимаем sing-box сервер на своём VPS — коробка будет
дозваниваться до него как до exit. Для `EXIT_MODE=subscription` этот рунбук пропускаем.

## Предпосылки

- [ ] VPS с белым IP за границей (вне РФ), Debian/Ubuntu, Docker.
- [ ] Домен, A-запись → IP VPS (нужно для Hysteria2/Reality TLS-сертификата).
- [ ] Порт `443/udp` (Hy2) открыт на файрволе VPS.

## Шаги

1. **Стек на VPS.** Скопировать [`stacks/vps-egress/`](../../stacks/vps-egress/) на сервер,
   прочитать его [README](../../stacks/vps-egress/README.md).
2. **Секрет.** `cp .env.example .env`, задать `HY2_PASSWORD` (сильный). `.env` и отрендеренный
   `sing-box.json` — в `.gitignore`.
3. **Домен/почта.** В `sing-box.json.example` указать свой домен и email для ACME (Let's Encrypt).
4. **Рендер и запуск.** `sh build.sh` → рендерит `sing-box.json` из шаблона, `docker compose up -d`.
   sing-box сам получит TLS-сертификат по ACME.
5. **Файрвол VPS.** Разрешить `443/udp`. По желанию — ограничить источник домашним IP (но он
   динамический — обычно оставляют открытым).
6. **Клиент.** На коробке в `stacks/singbox-gateway/.env` прописать `VPS_HY2_PASSWORD`, в корневом
   `.env` — `EXIT_MODE=vps`, `VPS_HOST`, `VPS_HY2_PORT`; пересобрать шлюз (рунбук 02, шаг 3–4).

> Черновик: Reality (xray) как второй транспорт — по образцу «Заставы», добавим при необходимости.
> Базовый вариант — Hysteria2, его достаточно.

## Проверка

- [ ] На VPS: `docker compose ps` — sing-box healthy, сертификат получен (логи без ACME-ошибок).
- [ ] `443/udp` слушается на VPS.
- [ ] С коробки через шлюз: выходной IP = IP VPS (`curl -x socks5h://127.0.0.1:PORT https://api.ipify.org`).

## Откат

- `docker compose down` на VPS — сервер остановлен; коробка с `EXIT_MODE=vps` теряет обход
  (переключить на `subscription` или починить сервер).
- Проблема с сертификатом → проверить A-запись домена и доступность `443`.
