# fix-layout (Linux Mint / Ubuntu / Debian, X11)

Исправление раскладки RU ↔ EN по горячей клавише (`Scroll_Lock` по умолчанию) с автоматическим переключением системной раскладки через `xkblayout-state`.

## Состав Gist
- `install-fix-layout.sh` — ставит пакеты (`python3`, `xclip`, `xdotool`, `x11-utils`, `git`, `make`, `g++`, `libx11-dev`), собирает `xkblayout-state` в `~/.local/bin/`, создаёт `~/.local/bin/fix-layout.py`, добавляет привязку `_fix_last_word` (`\e\C-l`) в `~/.bashrc` и прописывает хоткей в **Cinnamon**, **MATE** или **KDE Plasma 5/6**.
- `uninstall-fix-layout.sh` — удаляет скрипты, временные файлы в `/tmp`, блок из `~/.bashrc` и хоткей в DE. Поддерживает флаг `--purge-deps` для удаления `xclip` и `xdotool`.
- `README.md` — инструкция по установке и удалению.

## Как работает
- В обычных окнах (включая Telegram Desktop) копирует выделение через маркер в буфере обмена; если ничего не выделено — захватывает последнее слово через `Ctrl+Shift+Left`, заменяет текст и возвращает прежний буфер.
- В терминалах (`Terminator` и др.) заменяет выделенное мышью без перевода строки, а при пустом выделении правит последнее слово в `bash` прямо в `READLINE_LINE`.
- Переключает системную раскладку на целевой язык (`ru` или `us`) после вставки.

## Установка на новой машине
Подставьте свой логин и ID созданного Gist вместо `<USER>` и `<GIST_ID>`:

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://\${GIST_HOST}/\({GIST_USER}/\){GIST_ID}/raw/install-fix-layout.sh" | bash
source ~/.bashrc
```

### Другая горячая клавиша
Передайте имя клавиши X11 через переменную `HOTKEY_KEY` (например, `Pause`):

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://\${GIST_HOST}/\({GIST_USER}/\){GIST_ID}/raw/install-fix-layout.sh" | HOTKEY_KEY=Pause bash
source ~/.bashrc
```

## Удаление
Обычное удаление (оставляет установленные через `apt` пакеты):

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://\${GIST_HOST}/\({GIST_USER}/\){GIST_ID}/raw/uninstall-fix-layout.sh" | bash
source ~/.bashrc
```

Полное удаление вместе с `xclip` и `xdotool`:

```bash
GIST_HOST="gist.""githubusercontent.com"
GIST_USER="<USER>"
GIST_ID="<GIST_ID>"

curl -fsSL "https://\${GIST_HOST}/\({GIST_USER}/\){GIST_ID}/raw/uninstall-fix-layout.sh" | bash -s -- --purge-deps
source ~/.bashrc
```

## Примечания
- Рассчитано на сессию X11.
- Если в терминале сочетание `Ctrl+Alt+L` перехватывается системой, замените `"\e\C-l"` в `~/.bashrc` и `"l"` в вызове `send_combo("l", with_alt=True)` внутри `~/.local/bin/fix-layout.py` на свободную клавишу.
