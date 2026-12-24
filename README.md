# fix-layout (Linux Mint / Ubuntu / Debian, X11 + Wayland)

Исправление раскладки RU ↔ EN по горячей клавише (`Scroll_Lock` по умолчанию) с автоматическим определением типа сессии (`X11` / `Wayland`) и переключением системной раскладки.

## Состав Gist

- `install-fix-layout.sh` — ставит пакеты для X11 и Wayland (`python3`, `xclip`, `xdotool`, `x11-utils`, `wl-clipboard`, `ydotool`, `git`, `make`, `g++`, `libx11-dev`), собирает `xkblayout-state` в `~/.local/bin/`, создаёт универсальный `~/.local/bin/fix-layout.py`, добавляет привязку `_fix_last_word` (`\e\C-l`) в `~/.bashrc` и прописывает хоткей в **Cinnamon**, **MATE** или **KDE Plasma 5/6**.
- `uninstall-fix-layout.sh` — удаляет скрипты, временные файлы в `/tmp`, блок из `~/.bashrc` и хоткей в DE. Флаг `--purge-deps` дополнительно удаляет `xclip`, `xdotool`, `wl-clipboard` и `ydotool`.
- `README.md` — инструкция по установке и удалению.

## Как работает в X11 и Wayland

- **X11:** буфер обмена через `xclip`, нажатия клавиш через `xdotool`, определение активного терминала через `xprop` (`WM_CLASS`), переключение раскладки через `xkblayout-state`.
- **Wayland:** буфер обмена через `wl-clipboard` (`wl-copy` / `wl-paste`), нажатия клавиш через `ydotool` (коды evdev через `/dev/uinput`), переключение раскладки через D-Bus (`org.kde.keyboard` в Plasma, `org.Cinnamon` в Cinnamon).
- **Поведение в окнах:** в обычных программах (включая Telegram Desktop) выделение копируется через маркер в буфере обмена; при пустом выделении захватывается последнее слово (`Ctrl+Shift+Left`), текст заменяется, а старый буфер восстанавливается.
- **Терминалы (`Terminator` и др.):** выделенное мышью заменяется без перевода строки, а при пустом выделении последнее слово правится в `bash` прямо в `READLINE_LINE`.

## Установка на новой машине

Подставьте свой логин и ID созданного Gist вместо `<USER>` и `<GIST_ID>`:

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://${GIST_HOST}/${GIST_USER}/${GIST_ID}/raw/install-fix-layout.sh" | bash
source ~/.bashrc
```

### Другая горячая клавиша

Передайте имя клавиши через переменную `HOTKEY_KEY` (например, `Pause`):

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://${GIST_HOST}/${GIST_USER}/${GIST_ID}/raw/install-fix-layout.sh" | HOTKEY_KEY=Pause bash
source ~/.bashrc
```

## Удаление

Обычное удаление (оставляет установленные через `apt` пакеты):

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://${GIST_HOST}/${GIST_USER}/${GIST_ID}/raw/uninstall-fix-layout.sh" | bash
source ~/.bashrc
```

Полное удаление вместе с `xclip`, `xdotool`, `wl-clipboard` и `ydotool`:

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://${GIST_HOST}/${GIST_USER}/${GIST_ID}/raw/uninstall-fix-layout.sh" | bash -s -- --purge-deps
source ~/.bashrc
```

## Примечания

- Для работы `ydotool` в Wayland-сессии после первой установки выйдите из системы и зайдите снова, чтобы применилось добавление пользователя в группу `input`.
- Если в терминале сочетание `Ctrl+Alt+L` перехватывается системой, замените `"\e\C-l"` в `~/.bashrc` и `"l"` в вызове `send_combo("l", with_alt=True)` внутри `~/.local/bin/fix-layout.py` на свободную клавишу.
