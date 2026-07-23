# Рунбук 02 — Шлюз обхода (sing-box)

Исполняешь: **ты или агент, под подтверждение**. Риск: средний (сетевой шлюз).

Ядро проекта. Поднимаем sing-box-lx на коробке (форк с `xhttp`+AmneziaWG, см.
[ADR-0007](../decisions/0007-gateway-core-singbox-lx-fork.md)): TUN-инбаунд, ruleset
(заблокированное → exit, остальное → напрямую), outbound по `EXIT_MODE`. Роутер сюда ещё не
заворачивает трафик — это рунбук 04; здесь доводим шлюз до рабочего состояния и тестируем
локально через `local-in` (socks 127.0.0.1:1080).

## Шаги

1. **Стек.** Перейти в [`stacks/singbox-gateway/`](../../stacks/singbox-gateway/), прочитать
   его [README](../../stacks/singbox-gateway/README.md).
2. **Секреты.** `cp .env.example .env` в папке стека, заполнить под свой `EXIT_MODE`:
   - `subscription` → готовый выход (тег `exit`) в `./.env`: либо **`OUTBOUND_JSON`** (VLESS/Reality/
     xhttp, SS…), либо **`ENDPOINT_JSON`** для WireGuard/AmneziaWG (WG в sing-box — `endpoint`,
     с 1.11). Если задан `ENDPOINT_JSON`, он в приоритете — очистить, чтобы вернуться на outbound
     (так и переключаемся между протоколами вручную до панели).
   - `vps` → `VPS_HY2_PASSWORD=...` (+ `VPS_HOST`/`VPS_HY2_PORT` из корневого `.env`).
   `.env` и отрендеренный `config.json` — в `.gitignore`. Маппинг полей из `vless://`-ссылки и из
   AmneziaWG `.conf` — в `.env.example`.
3. **Сборка образа ядра.** Образа у форка нет — собираем: `docker compose build` скомпилит
   sing-box-lx на пиннутом `LX_TAG` (см. `Dockerfile`). ~1–2 мин.
4. **Рендер конфига.** `sh build.sh` — соберёт `config.json` из `config.json.example`:
   подставит exit-outbound, TUN-инбаунд и ruleset (`geosite:ru-blocked` → exit; приватные сети,
   `LAN_SUBNET` → direct). Провалидировать до запуска:
   `docker compose run --rm singbox-gateway check -c /etc/sing-box/config.json`.
5. **Запуск.** `docker compose up -d`. Контейнеру нужны `NET_ADMIN` и `/dev/net/tun` (уже в compose).
6. **Локальный тест обхода** прямо с коробки через `local-in` (socks 127.0.0.1:1080), не трогая
   роутер: `curl -x socks5h://127.0.0.1:1080 https://api.ipify.org` → должен вернуть IP exit.

> Прогнано на коробке №1 (23.07.2026, sing-box-lx `v1.14.0-lx.15`): провайдерская VLESS/Reality/
> xhttp-ссылка («VK»-маскировка) поднялась, socks-тест дал немецкий IP (Berlin, DE). Квирки —
> ниже.

## Квирки sing-box 1.14 / коробки (пойманные вживую)

- **Строгий JSON:** поле-комментарий `_comment` в конфиге ядро отвергает (`unknown field`) —
  документация только в README/Dockerfile, не в `config.json`.
- **Формат DNS-серверов сменился** (1.14 удалил legacy): не `{"address":"tls://1.1.1.1"}`, а
  типизированно — `{"type":"tls","server":"1.1.1.1","detour":"exit"}`, локальный — `{"type":"local"}`.
- **`route.default_domain_resolver` обязателен:** хостнейм выхода (`server`) резолвим сервером
  `local` — **мимо туннеля** (иначе курица-яйцо: чтобы поднять exit, надо сперва его отрезолвить).
- **URL rule-set runetfreedom:** актуальный —
  `.../runetfreedom/russia-v2ray-rules-dat/release/sing-box/rule-set-geosite/geosite-ru-blocked.srs`
  (старый `russia-blocked-geosite/.../rule-set/` отдаёт 404).
- **`download_detour: direct`, НЕ `exit`:** geoset качаем напрямую (коробка достаёт github из RU,
  проверено http 200). Через `exit` была гонка на старте: WG-выход ещё не сделал handshake →
  `rule-set: WireGuard is not ready yet` → краш-луп. Direct развязывает старт от туннеля (и это
  честнее к fail-open: шлюз стартует, даже если exit лёг).
- **AmneziaWG (endpoint):** прогнан вживую — поля обфускации в корне endpoint'а
  (`jc/jmin/jmax`, `s1-s4`, `h1-h4` как `"min-max"`, `i1` в тег-формате `<r N><b 0x..>`), выход
  дал финский IP (Helsinki). `system:false` — userspace-WG (gVisor), лишних caps не надо.
- **Шум в логах `listen egress member on docker0 ... address already in use`:** в host-режиме
  WG пытается слушать egress на всех интерфейсах, включая **выключенный** `docker0` — безвредно
  (WG работает через `enp3s0f0`), но спамит раз в секунду. Прицельный выбор интерфейса — с
  рунбуком 04 (там же решаем host-networking коробки).
- **⚠️ TUN `auto_route` кладёт прямой интернет самой коробки:** с поднятым шлюзом ICMP наружу
  идёт, а TCP/HTTPS собственного трафика коробки — таймаут (перехватывается в TUN, обратный путь
  direct ломается). Для теста выхода это неважно (socks-инбаунд не зависит от auto_route), но
  **раздачу в LAN и исключение собственного трафика коробки решаем в рунбуке 04** (капчур только
  форвардируемого трафика: tproxy или route-правила). До рунбука 04 шлюз держим опущенным.

## Проверка

- [x] `docker compose ps` — контейнер `singbox-gateway` в статусе healthy (healthcheck = socks→exit→ipify).
- [x] Через socks-инбаунд выходной IP = exit. Проверено на коробке №1 на двух протоколах:
      VLESS/Reality/xhttp → `196.240.57.162` **Berlin, DE**; AmneziaWG → `31.76.51.208`
      **Helsinki, FI**. Прямой IP коробки при этом российский. Переключение — сменой выхода в `./.env`.
- [ ] **Hysteria2 (свой VPS) и «чистый» VLESS Reality (tcp/grpc/ws) — пока НЕ тестировали:**
      нет выхода под них. Ядро оба умеет; обкатаем обязательно, как только появится
      соответствующий выход (Hy2 — по рунбуку A / свой VPS; чистый Reality — провайдерский либо свой).
- [x] Конфиг проходит `sing-box check` без ошибок и предупреждений.
- [ ] Прямой (российский/локальный) ресурс мимо туннеля — **проверяется в рунбуке 04** вместе с
      раздачей в LAN (сейчас auto_route ломает прямой трафик самой коробки, см. квирк выше).
- [ ] Падение exit не вешает проксируемые соединения (fail-open) — с реальной раздачей, рунбук 04.

## Откат

- `docker compose down` — шлюз выключен, коробка обычный LAN-хост. Пока роутер на неё не
  заворачивает (рунбук 04 ещё не сделан) — на дом это не влияет.
- Плохой рендер конфига → починить `.env`/`config.json.example`, `sh build.sh`, `up -d`.
