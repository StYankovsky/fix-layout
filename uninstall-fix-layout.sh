#!/usr/bin/env bash
set -euo pipefail

PURGE_DEPS=0
for arg in "$@"; do
    case "$arg" in
        --purge-deps)
            PURGE_DEPS=1
            ;;
        *)
            echo "Неизвестный аргумент: $arg (поддерживается: --purge-deps)" >&2
            exit 1
            ;;
    esac
done

BIN_DIR="$HOME/.local/bin"
SCRIPT_PATH="$BIN_DIR/fix-layout.py"
XKB_BIN="$BIN_DIR/xkblayout-state"
BASHRC="$HOME/.bashrc"

echo "=== [1/3] Удаление скриптов и временных файлов ==="
rm -f "$SCRIPT_PATH" "$XKB_BIN" /tmp/fix-layout.lock /tmp/fix-layout-target

echo "=== [2/3] Очистка $BASHRC ==="
if [[ -f "$BASHRC" ]] && grep -q "# >>> fix-layout bash hook >>>" "$BASHRC"; then
    python3 - "$BASHRC" << 'EOF'
from pathlib import Path
import re
import sys

p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
pattern = r"\n?# >>> fix-layout bash hook >>>.*?# <<< fix-layout bash hook <<<\n?"
cleaned = re.sub(pattern, "\n", text, flags=re.DOTALL)
p.write_text(cleaned, encoding="utf-8")
EOF
fi

echo "=== [3/3] Удаление горячей клавиши ==="
DE_RAW="${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}"
DE_LOWER="$(echo "$DE_RAW" | tr '[:upper:]' '[:lower:]')"

unbind_cinnamon() {
    local base="/org/cinnamon/desktop/keybindings"
    local slot="custom-fix-layout"
    local current
    current="$(dconf read "$base/custom-list" 2>/dev/null || echo "@as []")"

    if [[ "$current" == *"'$slot'"* ]]; then
        local updated
        updated="$(python3 -c '
import ast, sys
items = ast.literal_eval(sys.argv[1])
items = [x for x in items if x != sys.argv[2]]
print("@as []" if not items else str(items))
' "$current" "$slot")"
        dconf write "$base/custom-list" "$updated"
    fi

    dconf reset -f "$base/custom-keybindings/$slot/" || true
    echo "Хоткей удалён из Cinnamon."
}

unbind_mate() {
    dconf reset -f "/org/mate/desktop/keybindings/custom-fix-layout/" || true
    echo "Хоткей удалён из MATE."
}

unbind_kde() {
    rm -f "$HOME/.local/share/applications/fix-layout.desktop"

    local kwrite="kwriteconfig5"
    local kquit="kquitapp5"
    local kstart="kstart5"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwrite="kwriteconfig6"
        kquit="kquitapp6"
        kstart="kstart6"
    fi

    "$kwrite" --file kglobalshortcutsrc --group "services" --group "fix-layout.desktop" --key "_launch" --delete || true
    "$kquit" kglobalaccel >/dev/null 2>&1 || true
    nohup "$kstart" kglobalacceld >/dev/null 2>&1 || nohup kglobalaccel5 >/dev/null 2>&1 || true
    echo "Хоткей удалён из KDE Plasma."
}

if [[ "$DE_LOWER" == *"cinnamon"* ]]; then
    unbind_cinnamon
elif [[ "$DE_LOWER" == *"mate"* ]]; then
    unbind_mate
elif [[ "$DE_LOWER" == *"kde"* || "$DE_LOWER" == *"plasma"* ]]; then
    unbind_kde
else
    echo "DE ($DE_RAW) не распознан — если назначали хоткей вручную, удалите его в параметрах клавиатуры."
fi

if [[ "$PURGE_DEPS" -eq 1 ]]; then
    echo "=== Удаление пакетов xclip, xdotool, wl-clipboard и ydotool ==="
    sudo apt purge -y xclip xdotool wl-clipboard ydotool
    sudo apt autoremove -y
fi

echo "Готово! Перезапустите терминал (или выполните 'source ~/.bashrc')."
