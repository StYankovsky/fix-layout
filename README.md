# fix-layout (Linux Mint / Ubuntu / Debian, X11 + Wayland)

Исправление раскладки RU ↔ EN по горячей клавише (`Scroll_Lock` по умолчанию) с автоматическим определением типа сессии (`X11` / `Wayland`) и переключением системной раскладки.

## Состав репозитория

- `install-fix-layout.sh` — ставит пакеты для X11 и Wayland (`python3`, `xclip`, `xdotool`, `x11-utils`, `wl-clipboard`, `ydotool`, `git`, `make`, `g++`, `libx11-dev`), собирает `xkblayout-state` в `~/.local/bin/`, создаёт универсальный `~/.local/bin/fix-layout.py`, добавляет привязку `_fix_last_word` (`\e\C-l`) в `~/.bashrc` и прописывает хоткей в **Cinnamon**, **MATE** или **KDE Plasma 5/6**.
- `uninstall-fix-layout.sh` — удаляет скрипты, временные файлы в `/tmp`, блок из `~/.bashrc` и хоткей в DE. Флаг `--purge-deps` дополнительно удаляет `xclip`, `xdotool`, `wl-clipboard` и `ydotool`.
- `README.md` — инструкция по установке и удалению.

## Как работает в X11 и Wayland

- **X11:** буфер обмена через `xclip`, нажатия клавиш через `xdotool`, определение активного терминала через `xprop` (`WM_CLASS`), переключение раскладки через `xkblayout-state`.
- **Wayland:** буфер обмена через `wl-clipboard` (`wl-copy` / `wl-paste`), нажатия клавиш через `ydotool` (коды evdev через `/dev/uinput`), переключение раскладки через D-Bus (`org.kde.keyboard` в Plasma, `org.Cinnamon` в Cinnamon).
- **Обычные окна (включая Telegram Desktop):** выделение копируется через маркер в буфере обмена; при пустом выделении захватывается последнее слово (`Ctrl+Shift+Left`), текст заменяется, а прежний буфер восстанавливается.
- **Терминалы (`Terminator` и др.):** выделенное мышью заменяется без перевода строки, а при пустом выделении последнее слово правится в `bash` прямо в `READLINE_LINE`.

## Установка на новой машине

Подставьте свой логин и имя репозитория вместо `<USER>` и `<REPO>`.

### Вариант 1: через `git clone` (без `curl | bash`)

~~~bash
GH_HOST="git""hub.com"
GH_USER="<USER>"
GH_REPO="<REPO>"

git clone "https://${GH_HOST}/${GH_USER}/${GH_REPO}.git"
cd "$GH_REPO"
chmod +x install-fix-layout.sh uninstall-fix-layout.sh
./install-fix-layout.sh
source ~/.bashrc
~~~

### Вариант 2: одной командой из ветки `main`

~~~bash
RAW_HOST="raw.""githubusercontent.com"
GH_USER="<USER>"
GH_REPO="<REPO>"

curl -fsSL "https://${RAW_HOST}/${GH_USER}/${GH_REPO}/main/install-fix-layout.sh" | bash
source ~/.bashrc
~~~

### Другая горячая клавиша

Передайте имя клавиши через переменную `HOTKEY_KEY` (например, `Pause`):

~~~bash
HOTKEY_KEY=Pause ./install-fix-layout.sh
source ~/.bashrc
~~~

## Удаление

Обычное удаление (оставляет установленные через `apt` пакеты):

~~~bash
./uninstall-fix-layout.sh
source ~/.bashrc
~~~

Полное удаление вместе с `xclip`, `xdotool`, `wl-clipboard` и `ydotool`:

~~~bash
./uninstall-fix-layout.sh --purge-deps
source ~/.bashrc
~~~

## Примечания

- Для работы `ydotool` в Wayland-сессии после первой установки выйдите из системы и зайдите снова, чтобы применилось добавление пользователя в группу `input`.
- Если в терминале сочетание `Ctrl+Alt+L` перехватывается системой, замените `"\e\C-l"` в `~/.bashrc` и `"l"` в вызове `send_combo("l", with_alt=True)` внутри `~/.local/bin/fix-layout.py` на свободную клавишу.

## Синтаксис `HOTKEY_KEY` (модификаторы и сочетания)

Формат записи отличается между GTK-окружениями (Cinnamon, MATE) и KDE Plasma:

| Клавиша | Cinnamon / MATE (`dconf`) | KDE Plasma 5/6 (`kglobalshortcutsrc`) |
| --- | --- | --- |
| Ctrl | `<Primary>` или `<Control>` | `Ctrl` |
| Alt | `<Alt>` | `Alt` |
| Shift | `<Shift>` | `Shift` |
| Win / Super | `<Super>` | `Meta` |

### Схема записи нескольких клавиш

- **Cinnamon и MATE:** модификаторы перечисляются подряд в угловых скобках без пробелов и `+`, сразу за ними идёт имя клавиши (keysym): `<Модификатор1><Модификатор2>клавиша`.
  - Примеры: `Pause`, `<Shift>Pause`, `<Primary><Alt>l`, `<Super><Shift>space`.
- **KDE Plasma 5/6:** модификаторы и клавиша соединяются знаком `+` без угловых скобок: `Модификатор1+Модификатор2+Клавиша`.
  - Примеры: `Pause`, `Shift+Pause`, `Ctrl+Alt+L`, `Meta+Shift+Space`.

~~~bash
# Пример для Cinnamon / MATE
HOTKEY_KEY='<Primary><Alt>l' ./install-fix-layout.sh

# Пример для KDE Plasma 5/6
HOTKEY_KEY='Ctrl+Alt+L' ./install-fix-layout.sh
~~~
