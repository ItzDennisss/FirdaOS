#!/bin/bash
# FirdaOS - apply the bundled wallpaper once, on a user's first Plasma login.
#
# Started from /etc/xdg/autostart/firdaos-apply-wallpaper.desktop. It never
# prints errors: every unmet precondition ends in a silent `exit 0`.
#
# The wallpaper is applied only ONCE per user (marker file) and never when the
# user already picked a wallpaper of their own. Run with --force to re-apply it
# manually, ignoring both checks.

WALLPAPER="/usr/share/wallpapers/FirdaOS/firdaos-wallpaper.png"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/firdaos"
MARKER="$STATE_DIR/wallpaper-applied"
APPLETSRC="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"

force=0
[ "${1:-}" = "--force" ] && force=1

mark_done() {
    mkdir -p "$STATE_DIR" 2>/dev/null && : > "$MARKER" 2>/dev/null
    return 0
}

# True when the user already configured a wallpaper that is not a stock one.
user_has_custom_wallpaper() {
    [ -r "$APPLETSRC" ] || return 1
    # A non-default wallpaper plugin (slideshow, solid colour, ...) is a user choice.
    if grep -E '^wallpaperplugin=' "$APPLETSRC" | grep -qvxF 'wallpaperplugin=org.kde.image'; then
        return 0
    fi
    # An image outside the system wallpaper directories is a user choice.
    local img
    while IFS= read -r img; do
        img="${img#Image=}"
        img="${img#file://}"
        case "$img" in
            /usr/share/wallpapers/* | /usr/share/plasma/wallpapers/*) ;; # stock / ours
            /*) return 0 ;;                                               # custom file
            *) ;;                                                         # package name, e.g. "Next"
        esac
    done < <(grep -E '^Image=' "$APPLETSRC")
    return 1
}

# Wallpaper has been written into the user's Plasma configuration.
wallpaper_confirmed() {
    grep -qF 'firdaos-wallpaper.png' "$APPLETSRC" 2>/dev/null
}

# 1. Only inside a Plasma session (an unset variable is not a reason to bail out).
if [ -n "${XDG_CURRENT_DESKTOP:-}" ]; then
    case ":${XDG_CURRENT_DESKTOP}:" in *:KDE:*) ;; *) exit 0 ;; esac
fi

# 2. Prerequisites: the wallpaper exists and Plasma's tool is installed.
[ -r "$WALLPAPER" ] || exit 0
command -v plasma-apply-wallpaperimage >/dev/null 2>&1 || exit 0

# 3. Once per user, and never over a wallpaper the user chose themselves.
if [ "$force" -eq 0 ]; then
    [ -e "$MARKER" ] && exit 0
    if user_has_custom_wallpaper; then
        mark_done
        exit 0
    fi
fi

# 4. Apply. plasmashell may still be starting, and Plasma writes its config a
#    few seconds after a change, so retry and confirm before marking as done.
for _ in $(seq 1 12); do
    if plasma-apply-wallpaperimage "$WALLPAPER" >/dev/null 2>&1; then
        for _ in $(seq 1 15); do
            sleep 1
            if wallpaper_confirmed; then
                mark_done
                exit 0
            fi
        done
    fi
    sleep 3
done

exit 0
