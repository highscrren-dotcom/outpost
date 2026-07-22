# Рунбук 06 — Нотификации в Telegram

Исполняешь: **ты или агент, под подтверждение**. Риск: низкий.

Лёгкие алерты в ТГ на коробке: обрыв/восстановление обхода, падение сервиса, заполнение
диска, коробка онлайн после ребута, суточный heartbeat с апдейтами. Без Uptime Kuma —
bash + systemd ([ADR-0004](../decisions/0004-telegram-notifications-lite.md)).

## Что понадобится

- [ ] **Бот**: создать через [@BotFather](https://t.me/BotFather) → получить `TG_TOKEN`.
- [ ] **Chat id**: написать боту, узнать id (напр. через [@userinfobot](https://t.me/userinfobot)).

## Шаги

1. **Установка** (на коробке, из корня репо):
   ```sh
   sudo sh scripts/install-notify.sh
   ```
   Кладёт скрипты в `/usr/local/bin`, юниты в `/etc/systemd/system`, создаёт
   `/etc/outpost/telegram.env` (0600) из примера, включает таймер и boot-сервис.
2. **Секреты**: вписать `TG_TOKEN` и `TG_CHAT` в `/etc/outpost/telegram.env`.
   При желании — пороги диска и список контейнеров там же (см. пример).
3. **Тест отправки**:
   ```sh
   /usr/local/bin/outpost-notify.sh 'тест Форпост'      # должно прийти в ТГ
   DRY=1 /usr/local/bin/outpost-health.sh --dry          # печатает, не шлёт
   ```

## Что и когда шлётся

| Событие | Триггер | Как часто проверяется |
|---|---|---|
| Обход упал/поднялся | exit-туннель (127.0.0.1:1080) молчит/ожил | каждые 5 мин |
| Сервис упал/ожил | контейнер не `running` | каждые 5 мин |
| Диск | пересёк порог warn/crit | каждые 5 мин |
| Коробка онлайн | загрузка (boot) | однократно при старте |
| Heartbeat | «жив» + апдейты | раз в сутки, ≥09:00 |

Алерт шлётся **только на смене состояния** (файл `/var/lib/outpost/health.state`) — без спама.

## Проверка

- [ ] `systemctl list-timers outpost-health.timer` — таймер активен, next в пределах 5 мин.
- [ ] `outpost-notify.sh 'тест'` доходит в ТГ.
- [ ] Остановить sing-box (`docker stop singbox-gateway`) → в течение ~5 мин прилетает
      «обход недоступен» и «сервис недоступен»; вернуть — прилетает восстановление.
- [ ] Ребут коробки → приходит «Форпост онлайн».

## Откат

```sh
systemctl disable --now outpost-health.timer outpost-boot-notify.service
rm -f /etc/systemd/system/outpost-*.{service,timer} /usr/local/bin/outpost-{notify,health,boot-notify}.sh
systemctl daemon-reload
```
Секреты `/etc/outpost/telegram.env` удалить вручную при необходимости.
