# Architecture Decision Records (ADR)

Каждое значимое архитектурное решение фиксируется отдельным файлом в формате MADR.

- Формат: `NNNN-краткое-название.md`, нумерация по порядку.
- Шаблон: [`0000-template.md`](0000-template.md).
- Статусы: `Proposed` → `Accepted` → (`Deprecated` / `Superseded by NNNN`).
- Меняешь решение — не редактируешь старое молча, а добавляешь новый ADR и помечаешь старый `Superseded`.

## Список

- [0001](0001-debian-docker-no-hypervisor.md) — Debian + Docker Compose, без гипервизора
- [0002](0002-gateway-on-box-not-router.md) — шлюз обхода на коробке, а не PassWall на роутере
- [0003](0003-dual-exit-vps-or-subscription.md) — два выхода: свой VPS или подписка
- [0004](0004-telegram-notifications-lite.md) — лёгкие ТГ-нотификации (bash + systemd, не Uptime Kuma)
- [0005](0005-webui-and-one-command-installer.md) — веб-панель (Go) + инсталлятор одной командой
- [0006](0006-config-generated-from-template-and-ui-state.md) — config.json из git-шаблона + стейта панели
