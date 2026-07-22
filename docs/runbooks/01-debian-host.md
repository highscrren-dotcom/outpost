# Рунбук 01 — Debian на Mac mini

Исполняешь: **ты ставишь ОС → дальше ты или агент**. Риск: средний (можно отрезать сеть/ssh).

Ставим базу: Debian 13, статический доступ, ssh по ключу, Docker. Всё последующее — в контейнерах.

## Шаги

1. **Установочная флешка.** Готовится заранее на любом Windows-ПК — пошагово в
   [рунбуке 00, раздел «Установочная флешка»](00-prerequisites.md#установочная-флешка-debian-делаем-на-windows).
   Ключевое: образ `debian-13.x-amd64-netinst.iso` (netinst, **amd64** — Mac mini 2014 =
   Intel x86-64) с [debian.org](https://www.debian.org/download), запись строго в
   **DD-режиме** (Rufus «DD Image mode» или balenaEtcher). Прошивки включены в
   официальный образ с Debian 12 — ethernet заводится из коробки.
2. **Загрузка Mac mini с USB.** Вставить флешку, включить, держать **⌥ Option (Alt)** →
   выбрать **EFI Boot**. Дальше мастер (прогнано на реальной коробке, Debian 13.6):
   - **Graphical install**; язык — English (ошибки проще гуглить), локация — своя (таймзона),
     hostname — `outpost`, домен — пустой.
   - **Пароль root оставить пустым** (оба поля): root отключается, а первый пользователь
     автоматически попадает в группу `sudo`.
   - Разметка: «Guided — use entire disk» → ⚠️ выбрать **внутренний SSD** (`BOX_DISK`),
     не флешку → «All files in one partition» → записать изменения.
   - **Software selection:** снять «Debian desktop environment» и «GNOME», оставить
     **«SSH server»** + **«standard system utilities»** (headless).
   - GRUB — на внутренний диск; на Маках вопрос **«Force GRUB installation to the EFI
     removable media path?» → Yes**, иначе прошивка может не найти загрузчик.
   - Вынуть флешку → Continue; после перезагрузки — консоль `outpost login:`.
3. **Сеть.** Закрепить за коробкой `BOX_IP`, два варианта:
   - **А (обычный): DHCP-резервация** на роутере для MAC коробки (рунбук 04 тоже её использует).
   - **Б (роутер глючит / резервацию не даёт): статика на самой коробке.** Порядок важен:

   ```sh
   sudo ifdown enp3s0f0    # 1) FIRST take the iface down (dhcpcd releases the lease cleanly)
   # 2) edit /etc/network/interfaces — replace the dhcp block with:
   #      auto enp3s0f0                     <- "auto", NOT "allow-hotplug" (see quirks)
   #      iface enp3s0f0 inet static
   #          address 192.168.2.200/24
   #          gateway 192.168.2.254
   echo "nameserver 192.168.2.254" | sudo tee /etc/resolv.conf   # DNS: router for now, AdGuard later
   sudo ifup enp3s0f0      # 3) bring it up; check: ip -br a && ping -4 -c1 deb.debian.org
   ```

   Квирки Debian 13 (поймано на реальной коробке):
   - DHCP-клиент в trixie — **dhcpcd**: если остановить/убить его при живом интерфейсе, он
     снимает с интерфейса **все** адреса, включая уже добавленную статику. Отсюда правило
     «сначала `ifdown`, потом править конфиг».
   - Установщик пишет `allow-hotplug` — такие интерфейсы **не поднимаются** после
     `systemctl restart networking` (он делает `ifup -a`, а это только `auto`); сеть молча
     умирает до ребута. В статик-конфиге держать `auto`; лечение с консоли — `sudo ifup <iface>`.
   - `ping debian.org` может «не работать» при живом DNS: имя резолвится в AAAA, а глобального
     IPv6 нет — проверять `ping -4`.
   - Имя интерфейса на Mac mini 2014 — `enp3s0f0` (узнать своё: `ip -br a`).
4. **Пользователь и sudo.** Обычный пользователь + `sudo` (даётся сам, если пароль root в
   мастере оставили пустым); root-логин по ssh позже закроем. Если серверные шаги исполняет
   агент — владелец **один раз сам** выдаёт sudo без пароля:
   `echo "ПОЛЬЗОВАТЕЛЬ ALL=(ALL) NOPASSWD:ALL" | sudo tee /etc/sudoers.d/010-ПОЛЬЗОВАТЕЛЬ`
   и `sudo chmod 440 /etc/sudoers.d/010-ПОЛЬЗОВАТЕЛЬ`. Пароль, написанный агенту в чат,
   считать засвеченным — после установки сменить (`passwd`).
5. **SSH по ключу + харденинг.** Скопировать свой публичный ключ (`ssh-copy-id`), затем в
   `/etc/ssh/sshd_config`: `PasswordAuthentication no`, `PermitRootLogin no`. **До** рестарта
   sshd проверить, что вход по ключу уже работает (иначе лок-аут). Рестарт sshd.
6. **Bootstrap.** Прогнать [`scripts/host-bootstrap.sh`](../../scripts/host-bootstrap.sh):
   обновление, Docker CE + compose-plugin из официального репо Docker, timezone (`TIMEZONE`),
   `unattended-upgrades`, базовый `ufw` (только LAN + ssh), автовключение после сбоя питания
   (на Mac mini — юнит `outpost-autopoweron.service`, см. [hardware.md](../hardware.md)).
   Скрипт идемпотентен.

> Шаги 1–4 прогнаны на реальной коробке (июль 2026). Харденинг sshd и bootstrap финализируем
> по факту следующего прогона.

## Проверка

- [ ] `ssh user@BOX_IP` пускает **по ключу**, пароль отклоняется, root по ssh закрыт.
- [ ] `docker run --rm hello-world` отрабатывает.
- [ ] `docker compose version` показывает v2.
- [ ] `timedatectl` — верная зона (`TIMEZONE`).
- [ ] `ufw status` — открыты только нужные порты в пределах LAN.
- [ ] Тест питания: выдернуть кабель питания из коробки, воткнуть обратно —
      включается сама, без кнопки (`systemctl status outpost-autopoweron` — active/exited).

## Откат

- Внеполосный доступ — **монитор+клавиатура на самом Mac mini** (ssh может отвалиться).
- Сломал sshd → чинить с консоли коробки, вернуть `sshd_config`, рестарт.
- Сеть пропала после рестарта networking → с консоли `sudo ifup enp3s0f0`
  (квирк `allow-hotplug`, см. шаг 3); откат статики: вернуть бэкап
  `/etc/network/interfaces.bak-dhcp` и `sudo ifup enp3s0f0`.
- Совсем сломал ОС → переустановка с флешки (данных ещё нет).
- Автовключение не нужно → `systemctl disable --now outpost-autopoweron` (со следующей
  загрузки прошивка вернёт заводское «оставаться выключенным»).
