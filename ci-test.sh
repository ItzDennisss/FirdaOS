#!/bin/bash
# TEMPORARY test harness (removed before merge). Runs inside the built image.
set +e
echo "=== static checks"
ls -l /usr/libexec/firdaos/apply-wallpaper.sh /usr/share/wallpapers/FirdaOS/ /etc/xdg/autostart/firdaos-apply-wallpaper.desktop
find /usr/share/icons/hicolor -name 'firdaos-launcher.png' | sort
ls -l /usr/share/plasma/look-and-feel/*/contents/plasmoidsetupscripts/org.kde.plasma.kickoff.js
ls -l /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/firdaos-launcher-icon.js
grep -E '^(NAME|PRETTY_NAME|LOGO|VERSION_ID|ID)=' /usr/lib/os-release
desktop-file-validate /etc/xdg/autostart/firdaos-apply-wallpaper.desktop && echo "desktop file valid"
echo "=== diagnostics"
for f in /usr/share/plasma/look-and-feel/org.kde.breeze.desktop/contents/layouts/org.kde.plasma.desktop-layout.js \
         /usr/share/plasma/layout-templates/org.kde.plasma.desktop.defaultPanel/contents/layout.js \
         /usr/share/plasma/look-and-feel/org.fedoraproject.fedora.desktop/contents/layouts/org.kde.plasma.desktop-layout.js; do
  echo "--- $f"; cat "$f"; done
echo "--- fedora metadata"; cat /usr/share/plasma/look-and-feel/org.fedoraproject.fedora.desktop/metadata.json | head -30
echo "--- LookAndFeelPackage grep"; grep -rn "LookAndFeelPackage" /etc /usr/share/kde* /usr/share/plasma 2>/dev/null | head
echo "--- kdedefaults"; ls -la /usr/share/kdedefaults 2>&1
echo "--- kickoff icon default"; grep -rn -B2 -A3 'name="icon"' /usr/share/plasma/plasmoids/org.kde.plasma.kickoff/contents/config/main.xml
echo "--- tools"; command -v dbus-run-session dbus-daemon dbus-launch kwin_wayland plasmashell desktop-file-validate
echo "--- repoquery"; dnf repoquery --available --qf '%{name}-%{version}' dolphin plasma-nm kscreen plasma-systemmonitor kdeplasma-addons 2>&1 | tail -10

echo "=== headless Plasma test"
dnf install -y dbus-daemon >/tmp/dbus-install.log 2>&1; tail -2 /tmp/dbus-install.log; command -v dbus-run-session
useradd -m -u 1000 tester
mkdir -p /run/user/1000 && chown tester:tester /run/user/1000 && chmod 700 /run/user/1000
cp /usr/share/wallpapers/FirdaOS/firdaos-wallpaper.png /home/tester/custom.png && chown tester: /home/tester/custom.png
cat > /tmp/session.sh <<'EOT'
export XDG_RUNTIME_DIR=/run/user/1000
export XDG_CURRENT_DESKTOP=KDE XDG_SESSION_DESKTOP=KDE XDG_SESSION_TYPE=wayland KDE_FULL_SESSION=true KDE_SESSION_VERSION=6
export QT_QUICK_BACKEND=software KWIN_COMPOSE=Q LIBGL_ALWAYS_SOFTWARE=1
export WAYLAND_DISPLAY=wayland-test QT_QPA_PLATFORM=wayland
APPLETS=$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc
kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --socket wayland-test >/tmp/kwin.log 2>&1 &
for i in $(seq 1 30); do [ -S "$XDG_RUNTIME_DIR/wayland-test" ] && break; sleep 1; done
ls -l "$XDG_RUNTIME_DIR"
plasmashell >/tmp/plasmashell.log 2>&1 &
for i in $(seq 1 60); do [ -s "$APPLETS" ] && break; sleep 1; done
sleep 20
echo "--- appletsrc after first start (launcher + wallpaper)"
grep -nE 'plugin=|^icon=|^Image=|wallpaperplugin' "$APPLETS"
echo "--- run apply-wallpaper.sh (first login)"
time /usr/libexec/firdaos/apply-wallpaper.sh; echo "exit=$?"
ls -l "$HOME/.local/state/firdaos/" 2>&1
grep -nE '^Image=|wallpaperplugin' "$APPLETS"
echo "--- second run must be a no-op"
time /usr/libexec/firdaos/apply-wallpaper.sh; echo "exit=$?"
echo "--- custom wallpaper must be respected"
rm -f "$HOME/.local/state/firdaos/wallpaper-applied"
plasma-apply-wallpaperimage "$HOME/custom.png"; echo "apply custom exit=$?"
sleep 15
grep -nE '^Image=' "$APPLETS"
/usr/libexec/firdaos/apply-wallpaper.sh; echo "exit=$?"
grep -nE '^Image=' "$APPLETS"
ls -l "$HOME/.local/state/firdaos/" 2>&1
echo "--- update script on existing profile: set stock icon then rerun not possible headless; dump final appletsrc"
cat "$APPLETS"
EOT
runuser -u tester -- dbus-run-session -- bash /tmp/session.sh
echo "=== kwin log"; tail -30 /tmp/kwin.log
echo "=== plasmashell log"; tail -60 /tmp/plasmashell.log
echo "=== done"
