#!/bin/bash
# Среда Сударева: установка на новый Мак одной командой, если папка из iCloud не появилась.
#   curl -fsSL https://sudarev.app/studio.sh | bash
# Скрипт публичный, секретов в нём нет: код лежит в закрытых репозиториях, без ключа владельца он ничего не скачает.
# Что делает: пароль Мака один раз → Command Line Tools → ключ владельца → код установщика с GitHub → tools/new-mac.sh run.
# Ключ на экран, в аргументы и в журналы не попадает. Повторный запуск безопасен.
set -uo pipefail
PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
OWNER_GH="6729727-wq"
GIT_BASE="${STUDIO_GIT_BASE:-https://github.com/$OWNER_GH}"
IN="${STUDIO_IN:-/dev/tty}"     # при запуске из curl stdin занят самим скриптом: вопросы — через терминал
CODE="$HOME/Projects/sudarev-os"
KEEP=""; trap '[ -z "$KEEP" ] || kill "$KEEP" 2>/dev/null' EXIT
say() { printf '\n\033[1m%s\033[0m\n' "$1"; }
die() { printf '\n✗ %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = Darwin ] || die "Этот установщик только для Мака."
if [ -z "${STUDIO_IN:-}" ]; then
  say "Пароль этого Мака — один раз (при вводе на экране ничего не видно)"
  sudo -v <"$IN" || die "Без пароля Мака инструменты не поставить."
  ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done ) & KEEP=$!
  if ! xcode-select -p >/dev/null 2>&1; then
    say "Command Line Tools: ставлю сам, 5–10 минут"
    F=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress; touch "$F"
    L="$(softwareupdate -l 2>/dev/null | sed -n 's/^[*] Label: //p' | grep 'Command Line Tools' | sort -V | tail -1)"
    [ -n "$L" ] && sudo -n softwareupdate -i "$L" --agree-to-license >/dev/null 2>&1
    rm -f "$F"
    xcode-select -p >/dev/null 2>&1 || die "Command Line Tools не поставились. Запусти команду ещё раз."
  fi
fi

say "Ключ владельца: «Пароли» → «Sudarev — ключ владельца», скопируй и вставь сюда (на экране не видно), Enter"
IFS= read -rs KEY <"$IN"; echo
case "$KEY" in SUDAREV-KEY-1.*) ;; *) die "Это не ключ владельца (должен начинаться с SUDAREV-KEY-1.)";; esac
STUDIO_GH="$(printf '%s' "${KEY#SUDAREV-KEY-1.}" | tr -d ' \n\r\t' | tr '_-' '/+' | base64 -D 2>/dev/null | sed -n 's/^GH_TOKEN=//p' | head -1)"
export STUDIO_GH

if [ ! -d "$CODE/.git" ]; then
  say "Скачиваю установщик"
  mkdir -p "$HOME/Projects"
  # токен — из окружения через помощник git: не попадает ни в адрес, ни в аргументы, ни в .git/config
  git -c credential.helper= -c 'credential.helper=!f() { echo username=x-access-token; echo "password=$STUDIO_GH"; }; f' clone -q "$GIT_BASE/sudarev-os" "$CODE" \
    || die "Не скачался код с GitHub: проверь интернет и ключ владельца."
fi
unset STUDIO_GH
printf '%s' "$KEY" | bash "$CODE/tools/autosetup.sh" key-save >/dev/null 2>&1 || { unset KEY; die "Ключ владельца не принят."; }
unset KEY
[ -n "${STUDIO_IN:-}" ] && exit 0   # пробный прогон: установщик скачан, ключ сохранён
exec bash "$CODE/tools/new-mac.sh" run <"$IN"
