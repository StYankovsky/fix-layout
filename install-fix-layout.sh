#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
SCRIPT_PATH="$BIN_DIR/fix-layout.py"
XKB_BIN="$BIN_DIR/xkblayout-state"
BASHRC="$HOME/.bashrc"
HOTKEY_NAME="Fix Keyboard Layout"
HOTKEY_KEY="${HOTKEY_KEY:-Scroll_Lock}"

echo "=== [1/5] Установка системных пакетов ==="
sudo apt update
sudo apt install -y python3 xclip xdotool x11-utils git make g++ libx11-dev

echo "=== [2/5] Сборка xkblayout-state ==="
mkdir -p "$BIN_DIR"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
REPO_HOST="github.com"
REPO_OWNER="nonpop"
REPO_NAME="xkblayout-state"
git clone --depth 1 "https://${REPO_HOST}/${REPO_OWNER}/${REPO_NAME}.git" "$TMP_DIR/xkblayout-state"
make -C "$TMP_DIR/xkblayout-state"
install -m 0755 "$TMP_DIR/xkblayout-state/xkblayout-state" "$XKB_BIN"

echo "=== [3/5] Создание $SCRIPT_PATH ==="
cat << 'EOF' > "$SCRIPT_PATH"
#!/usr/bin/env python3
import fcntl
from pathlib import Path
import subprocess
import time

EN = "`qwertyuiop[]asdfghjkl;'zxcvbnm,./~QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?"
RU = "ёйцукенгшщзхъфывапролджэячсмитьбю.ЁЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,"

en_to_ru = str.maketrans(EN, RU)
ru_to_en = str.maketrans(RU, EN)
XKB_TOOL = str(Path.home() / ".local/bin/xkblayout-state")
LOCK_FILE = "/tmp/fix-layout.lock"
TARGET_FILE = Path("/tmp/fix-layout-target")
SENTINEL = "__FIX_LAYOUT_EMPTY__"

TERMINAL_CLASSES = (
    "terminator",
    "gnome-terminal",
    "xfce4-terminal",
    "mate-terminal",
    "tilix",
    "konsole",
    "alacritty",
    "kitty",
    "wezterm",
    "xterm",
    "urxvt",
    "st-256color",
    "sakura",
    "guake",
    "tilda",
    "foot",
)

def get_clip(selection="clipboard"):
    res = subprocess.run(
        ["xclip", "-o", "-selection", selection],
        capture_output=True,
        text=True,
    )
    return res.stdout if res.returncode == 0 else ""

def set_clip(text, selection="clipboard"):
    proc = subprocess.Popen(
        ["xclip", "-i", "-selection", selection],
        stdin=subprocess.PIPE,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    proc.communicate(input=text.encode("utf-8"))

def is_terminal_window():
    win = subprocess.run(
        ["xdotool", "getactivewindow"],
        capture_output=True,
        text=True,
    )
    win_id = win.stdout.strip()
    if not win_id:
        return False
    prop = subprocess.run(
        ["xprop", "-id", win_id, "WM_CLASS"],
        capture_output=True,
        text=True,
    )
    wm_class = prop.stdout.lower()
    return any(term in wm_class for term in TERMINAL_CLASSES)

def send_combo(key_sym, with_shift=False, with_alt=False):
    cmd = ["xdotool", "keydown", "--clearmodifiers", "Control_L"]
    if with_alt:
        cmd.extend(["keydown", "Alt_L"])
    if with_shift:
        cmd.extend(["keydown", "Shift_L"])
    cmd.extend(["key", "--delay", "25", key_sym])
    if with_shift:
        cmd.extend(["keyup", "Shift_L"])
    if with_alt:
        cmd.extend(["keyup", "Alt_L"])
    cmd.extend(["keyup", "Control_L"])
    subprocess.run(
        cmd,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

def wait_for_copy(timeout_steps=15):
    for _ in range(timeout_steps):
        time.sleep(0.03)
        current = get_clip("clipboard")
        if current != SENTINEL:
            return current
    return SENTINEL

def convert_text(text):
    ru_count = sum(1 for ch in text if "а" <= ch.lower() <= "я" or ch.lower() == "ё")
    en_count = sum(1 for ch in text if "a" <= ch.lower() <= "z")
    if ru_count > en_count:
        return text.translate(ru_to_en), "us"
    return text.translate(en_to_ru), "ru"

def switch_layout(target_symbol):
    res = subprocess.run([XKB_TOOL, "print", "%S"], capture_output=True, text=True)
    symbols = res.stdout.splitlines()
    if target_symbol in symbols:
        idx = str(symbols.index(target_symbol))
        subprocess.run(
            [XKB_TOOL, "set", idx],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

def handle_terminal(old_clip):
    selected = get_clip("primary").rstrip("\r\n")
    if selected:
        send_combo("w", with_shift=False)
        time.sleep(0.05)
        converted, target_layout = convert_text(selected)
        set_clip(converted, "clipboard")
        time.sleep(0.08)
        send_combo("v", with_shift=True)
        time.sleep(0.45)
        set_clip(old_clip, "clipboard")
        set_clip("", "primary")
        switch_layout(target_layout)
        return

    TARGET_FILE.unlink(missing_ok=True)
    send_combo("l", with_alt=True)

    for _ in range(15):
        time.sleep(0.02)
        if TARGET_FILE.exists():
            target_layout = TARGET_FILE.read_text().strip()
            TARGET_FILE.unlink(missing_ok=True)
            if target_layout in ("ru", "us"):
                switch_layout(target_layout)
            break

def main():
    in_terminal = is_terminal_window()
    old_clip = get_clip("clipboard")

    if in_terminal:
        handle_terminal(old_clip)
        return

    set_clip(SENTINEL, "clipboard")
    time.sleep(0.05)

    send_combo("c", with_shift=False)
    selected = wait_for_copy()

    if selected == SENTINEL:
        send_combo("Left", with_shift=True)
        time.sleep(0.05)
        send_combo("c", with_shift=False)
        selected = wait_for_copy()

    if selected == SENTINEL or not selected:
        set_clip(old_clip, "clipboard")
        return

    converted, target_layout = convert_text(selected)

    set_clip(converted, "clipboard")
    time.sleep(0.10)
    send_combo("v", with_shift=False)
    time.sleep(0.55)

    set_clip(old_clip, "clipboard")
    switch_layout(target_layout)

if __name__ == "__main__":
    with open(LOCK_FILE, "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit(0)
        main()
EOF
chmod +x "$SCRIPT_PATH"

echo "=== [4/5] Настройка привязки в $BASHRC ==="
touch "$BASHRC"
if ! grep -q "# >>> fix-layout bash hook >>>" "$BASHRC"; then
    cat << 'EOF' >> "$BASHRC"

# >>> fix-layout bash hook >>>
_fix_last_word() {
    local before="${READLINE_LINE:0:READLINE_POINT}"
    local after="${READLINE_LINE:READLINE_POINT}"
    if [[ "$before" =~ ^(.*[[:space:]])?([^[:space:]]+)$ ]]; then
        local prefix="${BASH_REMATCH[1]}"
        local word="${BASH_REMATCH[2]}"
        local out
        out="$(python3 -c '
import sys
EN = "`qwertyuiop[]asdfghjkl;\x27zxcvbnm,./~QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?"
RU = "ёйцукенгшщзхъфывапролджэячсмитьбю.ЁЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,"
w = sys.argv[1]
ru = sum(1 for c in w if "а" <= c.lower() <= "я" or c.lower() == "ё")
en = sum(1 for c in w if "a" <= c.lower() <= "z")
if ru > en:
    conv, lang = w.translate(str.maketrans(RU, EN)), "us"
else:
    conv, lang = w.translate(str.maketrans(EN, RU)), "ru"
with open("/tmp/fix-layout-target", "w") as f:
    f.write(lang)
print(conv, end="")
' "$word")"
        READLINE_LINE="${prefix}${out}${after}"
        READLINE_POINT=$(( ${#prefix} + ${#out} ))
    fi
}
bind -x '"\e\C-l": _fix_last_word'
# <<< fix-layout bash hook <<<
EOF
fi

echo "=== [5/5] Регистрация горячей клавиши ($HOTKEY_KEY) ==="
DE_RAW="${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}"
DE_LOWER="$(echo "$DE_RAW" | tr '[:upper:]' '[:lower:]')"

bind_cinnamon() {
    local base="/org/cinnamon/desktop/keybindings"
    local slot="custom-fix-layout"
    local path="$base/custom-keybindings/$slot/"
    local current
    current="$(dconf read "$base/custom-list" 2>/dev/null || echo "@as []")"

    if [[ "$current" != *"'$slot'"* ]]; then
        if [[ "$current" == "@as []" || "$current" == "[]" || -z "$current" ]]; then
            dconf write "$base/custom-list" "['$slot']"
        else
            local updated="${current%]*}, '$slot']"
            dconf write "$base/custom-list" "$updated"
        fi
    fi

    dconf write "${path}name" "'$HOTKEY_NAME'"
    dconf write "${path}command" "'$SCRIPT_PATH'"
    dconf write "${path}binding" "['$HOTKEY_KEY']"
    echo "Хоткей $HOTKEY_KEY прописан в Cinnamon."
}

bind_mate() {
    local path="/org/mate/desktop/keybindings/custom-fix-layout/"
    dconf write "${path}name" "'$HOTKEY_NAME'"
    dconf write "${path}action" "'$SCRIPT_PATH'"
    dconf write "${path}binding" "'$HOTKEY_KEY'"
    echo "Хоткей $HOTKEY_KEY прописан в MATE."
}

bind_kde() {
    local desktop_dir="$HOME/.local/share/applications"
    local desktop_file="$desktop_dir/fix-layout.desktop"
    mkdir -p "$desktop_dir"

    cat << EOF > "$desktop_file"
[Desktop Entry]
Type=Application
Name=$HOTKEY_NAME
Exec=$SCRIPT_PATH
NoDisplay=true
X-KDE-Shortcuts=$HOTKEY_KEY
EOF

    local kwrite="kwriteconfig5"
    local kquit="kquitapp5"
    local kstart="kstart5"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwrite="kwriteconfig6"
        kquit="kquitapp6"
        kstart="kstart6"
    fi

    "$kwrite" --file kglobalshortcutsrc --group "services" --group "fix-layout.desktop" --key "_launch" "$HOTKEY_KEY,$HOTKEY_KEY,$HOTKEY_NAME"
    "$kquit" kglobalaccel >/dev/null 2>&1 || true
    nohup "$kstart" kglobalacceld >/dev/null 2>&1 || nohup kglobalaccel5 >/dev/null 2>&1 || true
    echo "Хоткей $HOTKEY_KEY прописан в KDE Plasma."
}

if [[ "$DE_LOWER" == *"cinnamon"* ]]; then
    bind_cinnamon
elif [[ "$DE_LOWER" == *"mate"* ]]; then
    bind_mate
elif [[ "$DE_LOWER" == *"kde"* || "$DE_LOWER" == *"plasma"* ]]; then
    bind_kde
else
    echo "Не удалось определить DE ($DE_RAW). Назначьте клавишу $HOTKEY_KEY вручную на команду: $SCRIPT_PATH"
fi

echo "Готово! Перезапустите терминал (или выполните 'source ~/.bashrc')."
