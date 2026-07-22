# Рунбук 02 — Шлюз обхода (sing-box)

Исполняешь: **ты или агент, под подтверждение**. Риск: средний (сетевой шлюз).

Ядро проекта. Поднимаем sing-box на коробке: TUN-инбаунд, ruleset (заблокированное → exit,
остальное → напрямую), outbound по `EXIT_MODE`. Роутер сюда ещё не заворачивает трафик —
это рунбук 04; здесь доводим шлюз до рабочего состояния и тестируем локально.

## Шаги

1. **Стек.** Перейти в [`stacks/singbox-gateway/`](../../stacks/singbox-gateway/), прочитать
   его [README](../../stacks/singbox-gateway/README.md).
2. **Секреты.** `cp .env.example .env` в папке стека, заполнить под свой `EXIT_MODE`:
   - `subscription` → `SUBSCRIPTION_URL=...` (VLESS/SS ссылка).
   - `vps` → `VPS_HY2_PASSWORD=...` (+ `VPS_HOST`/`VPS_HY2_PORT` из корневого `.env`).
   `.env` и отрендеренный `config.json` — в `.gitignore`.
3. **Рендер конфига.** `sh build.sh` — соберёт `config.json` из `config.json.example`:
   подставит exit-outbound, TUN-инбаунд и ruleset (`geosite:ru-blocked` → exit; `geoip:private`,
   `LAN_SUBNET`, `geosite:category-ru` → direct).
4. **Запуск.** `docker compose up -d`. Контейнеру нужны `NET_ADMIN` и `/dev/net/tun` (уже в compose).
5. **Локальный тест обхода** прямо с коробки, через сам sing-box (SOCKS/mixed-инбаунд на
   `127.0.0.1`), не трогая роутер.

> Черновик: финальный `config.json.example` (точные теги ruleset, формат парсинга подписки в
> outbound) доводим на реальной коробке с живым exit — здесь заложены рабочие значения по умолчанию.

## Проверка

- [ ] `docker compose ps` — контейнер `singbox-gateway` в статусе healthy.
- [ ] Через прокси sing-box заблокированный домен открывается, выходной IP = exit
      (`curl -x socks5h://127.0.0.1:PORT https://api.ipify.org`).
- [ ] Прямой (российский/локальный) ресурс идёт мимо туннеля (местный IP).
- [ ] Падение exit не вешает соединения (проксируемое уходит в direct — fail-open).
- [ ] Логи sing-box без ошибок конфигурации (`docker compose logs`).

## Откат

- `docker compose down` — шлюз выключен, коробка обычный LAN-хост. Пока роутер на неё не
  заворачивает (рунбук 04 ещё не сделан) — на дом это не влияет.
- Плохой рендер конфига → починить `.env`/`config.json.example`, `sh build.sh`, `up -d`.
