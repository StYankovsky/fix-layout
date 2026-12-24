#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="$HOME/.local/bin"
SCRIPT_PATH="$BIN_DIR/fix-layout.py"
XKB_BIN="$BIN_DIR/xkblayout-state"
BASHRC="$HOME/.bashrc"
HOTKEY_NAME="Fix Keyboard Layout"
HOTKEY_KEY="${HOTKEY_KEY:-Scroll_Lock}"

echo "=== [1/5] Установка системных пакетов (X11 + Wayland) ==="
sudo apt update
sudo apt install -y \
    python3 xclip xdotool x11-utils \
    wl-clipboard ydotool \
    git make g++ libx11-dev

if id -nG "$USER" | grep -vq '\binput\b'; then
    sudo usermod -aG input "$USER" || true
    echo "Пользователь $USER добавлен в группу input (для работы ydotool под Wayland потребуется перелогин)."
fi

if systemctl list-unit-files | grep -q '^ydotool'; then
    sudo systemctl enable --now ydotool >/dev/null 2>&1 || true
fi

echo "=== [2/5] Сборка xkblayout-state (для X11) ==="
mkdir -p "$BIN_DIR"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
REPO_HOST="git""hub.com"
REPO_OWNER="nonpop"
REPO_NAME="xkblayout-state"
git clone --depth 1 "https://${REPO_HOST}/${REPO_OWNER}/${REPO_NAME}.git" "$TMP_DIR/xkblayout-state"
make -C "$TMP_DIR/xkblayout-state"
install -m 0755 "$TMP_DIR/xkblayout-state/xkblayout-state" "$XKB_BIN"

echo "=== [3/5] Создание универсального $SCRIPT_PATH ==="
cat << 'FIX_LAYOUT_PY' > "$SCRIPT_PATH"
#!/usr/bin/env python3
import fcntl
import os
from pathlib import Path
import shutil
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
    "terminator", "gnome-terminal", "xfce4-terminal", "mate-terminal",
    "tilix", "konsole", "alacritty", "kitty", "wezterm", "xterm",
    "urxvt", "st-256color", "sakura", "guake", "tilda", "foot",
)
EVDEV_CODES = {
    "Control_L": 29, "Shift_L": 42, "Alt_L": 56,
    "w": 17, "l": 38, "c": 46, "v": 47, "Left": 105,
}

def is_wayland():
    s = os.environ.get("XDG_SESSION_TYPE", "").lower()
    return True if s == "wayland" else (False if s == "x11" else bool(os.environ.get("WAYLAND_DISPLAY")))

WAYLAND = is_wayland()

def get_clip(selection="clipboard"):
    if WAYLAND and shutil.which("wl-paste"):
        cmd = ["wl-paste", "--no-newline"] + (["--primary"] if selection == "primary" else [])
        res = subprocess.run(cmd, capture_output=True, text=True)
        return res.stdout if res.returncode == 0 else ""
    res = subprocess.run(["xclip", "-o", "-selection", selection], capture_output=True, text=True)
    return res.stdout if res.returncode == 0 else ""

def set_clip(text, selection="clipboard"):
    if WAYLAND and shutil.which("wl-copy"):
        cmd = ["wl-copy"] + (["--primary"] if selection == "primary" else [])
    else:
        cmd = ["xclip", "-i", "-selection", selection]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    p.communicate(input=text.encode("utf-8"))

def is_terminal_window():
    if WAYLAND and shutil.which("gdbus"):
        r = subprocess.run([
            "gdbus", "call", "--session", "--dest", "org.Cinnamon",
            "--object-path", "/org/Cinnamon", "--method", "org.Cinnamon.Eval",
            "global.display.focus_window ? global.display.focus_window.get_wm_class() : ''",
        ], capture_output=True, text=True)
        if any(t in r.stdout.lower() for t in TERMINAL_CLASSES):
            return True
    if WAYLAND and (not shutil.which("xdotool") or not shutil.which("xprop")):
        return False
    wid = subprocess.run(["xdotool", "getactivewindow"], capture_output=True, text=True).stdout.strip()
    if not wid:
        return False
    wm = subprocess.run(["xprop", "-id", wid, "WM_CLASS"], capture_output=True, text=True).stdout.lower()
    return any(t in wm for t in TERMINAL_CLASSES)

def send_combo(key_sym, with_shift=False, with_alt=False):
    if WAYLAND and shutil.which("ydotool"):
        mods = [EVDEV_CODES["Control_L"]] + ([EVDEV_CODES["Alt_L"]] if with_alt else []) + ([EVDEV_CODES["Shift_L"]] if with_shift else [])
        kc = EVDEV_CODES[key_sym]
        seq = [f"{m}:1" for m in mods] + [f"{kc}:1", f"{kc}:0"] + [f"{m}:0" for m in reversed(mods)]
        subprocess.run(["ydotool", "key", "-d", "25", *seq], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return
    cmd = ["xdotool", "keydown", "--clearmodifiers", "Control_L"]
    cmd += (["keydown", "Alt_L"] if with_alt else []) + (["keydown", "Shift_L"] if with_shift else [])
    cmd += ["key", "--delay", "25", key_sym]
    cmd += (["keyup", "Shift_L"] if with_shift else []) + (["keyup", "Alt_L"] if with_alt else []) + ["keyup", "Control_L"]
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def wait_for_copy(steps=15):
    for _ in range(steps):
        time.sleep(0.03)
        cur = get_clip("clipboard")
        if cur != SENTINEL:
            return cur
    return SENTINEL

def convert_text(text):
    ru = sum(1 for c in text if "а" <= c.lower() <= "я" or c.lower() == "ё")
    en = sum(1 for c in text if "a" <= c.lower() <= "z")
    return (text.translate(ru_to_en), "us") if ru > en else (text.translate(en_to_ru), "ru")

def switch_layout(sym):
    idx_fb = "1" if sym == "ru" else "0"
    if not WAYLAND and Path(XKB_TOOL).exists():
        syms = subprocess.run([XKB_TOOL, "print", "%S"], capture_output=True, text=True).stdout.splitlines()
        if sym in syms:
            subprocess.run([XKB_TOOL, "set", str(syms.index(sym))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return
    de = os.environ.get("XDG_CURRENT_DESKTOP", "").lower()
    if "kde" in de or "plasma" in de:
        q = shutil.which("qdbus6") or shutil.which("qdbus")
        if q:
            subprocess.run([q, "org.kde.keyboard", "/Layouts", "setLayout", idx_fb], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif "cinnamon" in de and shutil.which("gdbus"):
        subprocess.run([
            "gdbus", "call", "--session", "--dest", "org.Cinnamon",
            "--object-path", "/org/Cinnamon", "--method", "org.Cinnamon.Eval",
            f"imports.ui.status.keyboard.getInputSourceManager().inputSources[{idx_fb}].activate()",
        ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def handle_terminal(old_clip):
    selected = get_clip("primary").rstrip("\r\n")
    if selected:
        send_combo("w")
        time.sleep(0.05)
        conv, lang = convert_text(selected)
        set_clip(conv, "clipboard")
        time.sleep(0.08)
        send_combo("v", with_shift=True)
        time.sleep(0.45)
        set_clip(old_clip, "clipboard")
        set_clip("", "primary")
        switch_layout(lang)
        return
    TARGET_FILE.unlink(missing_ok=True)
    send_combo("l", with_alt=True)
    for _ in range(15):
        time.sleep(0.02)
        if TARGET_FILE.exists():
            lang = TARGET_FILE.read_text().strip()
            TARGET_FILE.unlink(missing_ok=True)
            if lang in ("ru", "us"):
                switch_layout(lang)
            break

def main():
    in_term = is_terminal_window()
    old_clip = get_clip("clipboard")
    if in_term:
        handle_terminal(old_clip)
        return
    set_clip(SENTINEL, "clipboard")
    time.sleep(0.05)
    send_combo("c")
    selected = wait_for_copy()
    if selected == SENTINEL:
        send_combo("Left", with_shift=True)
        time.sleep(0.05)
        send_combo("c")
        selected = wait_for_copy()
    if selected == SENTINEL or not selected:
        set_clip(old_clip, "clipboard")
        return
    conv, lang = convert_text(selected)
    set_clip(conv, "clipboard")
    time.sleep(0.10)
    send_combo("v")
    time.sleep(0.55)
    set_clip(old_clip, "clipboard")
    switch_layout(lang)

if __name__ == "__main__":
    with open(LOCK_FILE, "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit(0)
        main()
FIX_LAYOUT_PY
chmod +x "$SCRIPT_PATH"

echo "=== [4/5] Настройка привязки в $BASHRC ==="
touch "$BASHRC"
if ! grep -q "# >>> fix-layout bash hook >>>" "$BASHRC"; then
    cat << 'FIX_LAYOUT_BASHRC' >> "$BASHRC"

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
conv, lang = (w.translate(str.maketrans(RU, EN)), "us") if ru > en else (w.translate(str.maketrans(EN, RU)), "ru")
open("/tmp/fix-layout-target", "w").write(lang)
print(conv, end="")
' "$word")"
        READLINE_LINE="${prefix}${out}${after}"
        READLINE_POINT=$(( ${#prefix} + ${#out} ))
    fi
}
bind -x '"\e\C-l": _fix_last_word'
# <<< fix-layout bash hook <<<
FIX_LAYOUT_BASHRC
fi

echo "=== [5/5] Регистрация горячей клавиши ($HOTKEY_KEY) ==="
DE_RAW="${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}"
DE_LOWER="$(echo "$DE_RAW" | tr '[:upper:]' '[:lower:]')"
if [[ "$DE_LOWER" == *"cinnamon"* ]]; then
    base="/org/cinnamon/desktop/keybindings"
    slot="custom-fix-layout"
    cur="$(dconf read "$base/custom-list" 2>/dev/null || echo "@as []")"
    if [[ "$cur" != *"'$slot'"* ]]; then
        [[ "$cur" == "@as []" || "$cur" == "[]" || -z "$cur" ]] && dconf write "$base/custom-list" "['$slot']" || dconf write "$base/custom-list" "${cur%]*}, '$slot']"
    fi
    dconf write "$base/custom-keybindings/$slot/name" "'$HOTKEY_NAME'"
    dconf write "$base/custom-keybindings/$slot/command" "'$SCRIPT_PATH'"
    dconf write "$base/custom-keybindings/$slot/binding" "['$HOTKEY_KEY']"
elif [[ "$DE_LOWER" == *"mate"* ]]; then
    dconf write "/org/mate/desktop/keybindings/custom-fix-layout/name" "'$HOTKEY_NAME'"
    dconf write "/org/mate/desktop/keybindings/custom-fix-layout/action" "'$SCRIPT_PATH'"
    dconf write "/org/mate/desktop/keybindings/custom-fix-layout/binding" "'$HOTKEY_KEY'"
elif [[ "$DE_LOWER" == *"kde"* || "$DE_LOWER" == *"plasma"* ]]; then
    mkdir -p "$HOME/.local/share/applications"
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nNoDisplay=true\nX-KDE-Shortcuts=%s\n' "$HOTKEY_NAME" "$SCRIPT_PATH" "$HOTKEY_KEY" > "$HOME/.local/share/applications/fix-layout.desktop"
    kw="kwriteconfig5"; kq="kquitapp5"; ks="kstart5"
    command -v kwriteconfig6 >/dev/null 2>&1 && { kw="kwriteconfig6"; kq="kquitapp6"; ks="kstart6"; }
    "$kw" --file kglobalshortcutsrc --group "services" --group "fix-layout.desktop" --key "_launch" "$HOTKEY_KEY,$HOTKEY_KEY,$HOTKEY_NAME"
    "$kq" kglobalaccel >/dev/null 2>&1 || true
    nohup "$ks" kglobalacceld >/dev/null 2>&1 || nohup kglobalaccel5 >/dev/null 2>&1 || true
fi
echo "Готово! Перезапустите терминал (или выполните 'source ~/.bashrc')."
