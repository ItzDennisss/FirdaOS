FROM docker.io/library/debian:stable-slim AS packettracer
ADD https://archive.org/download/cisco-packet-tracer-901-ubuntu-64bit_202612/CiscoPacketTracer_901_Ubuntu_64bit.deb /tmp/pt.deb
RUN dpkg-deb -x /tmp/pt.deb /tmp/deb \
    && cd /tmp && /tmp/deb/opt/pt/packettracer.AppImage --appimage-extract > /dev/null

FROM quay.io/almalinuxorg/almalinux:10 AS putty
RUN dnf install -y gcc make cmake gtk3-devel perl \
    && curl -fsSL https://the.earth.li/~sgtatham/putty/0.85/putty-0.85.tar.gz | tar xz -C /tmp \
    && cmake -S /tmp/putty-0.85 -B /tmp/build \
    && cmake --build /tmp/build -j"$(nproc)" \
    && DESTDIR=/putty-root cmake --install /tmp/build --prefix /usr

FROM quay.io/almalinuxorg/almalinux-bootc:10

# Desktop: KDE Plasma 6 (EPEL + CRB) with the SDDM login manager, plus the
# essentials a usable desktop needs: file manager (dolphin), network applet
# (plasma-nm) and display settings (kscreen).
# (The base image already boots into graphical.target.)
RUN dnf install -y epel-release \
    && crb enable \
    && dnf install -y fastfetch plasma-desktop sddm konsole gtk3 dolphin plasma-nm kscreen \
    && systemctl enable sddm \
    && dnf clean all \
    && rm -f /var/log/dnf*.log /var/log/hawkey.log

# --- FirdaOS branding: wallpaper + "F" launcher icon ---------------------------
# Wallpaper, applied once per user at first Plasma login (see apply-wallpaper.sh).
COPY wallpapers/firdaos-wallpaper.png /usr/share/wallpapers/FirdaOS/firdaos-wallpaper.png
COPY scripts/apply-wallpaper.sh /usr/libexec/firdaos/apply-wallpaper.sh
# Launcher icon: hicolor PNGs 16-512 px, referenced by the icon name "firdaos-launcher".
COPY icons/hicolor/ /usr/share/icons/hicolor/
# Plasma scripts: setup script (new profiles) + update script (existing profiles).
COPY plasma/org.kde.plasma.kickoff.js /usr/share/firdaos/plasma/org.kde.plasma.kickoff.js
COPY plasma/firdaos-launcher-icon.js /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/firdaos-launcher-icon.js

RUN chmod 0755 /usr/libexec/firdaos/apply-wallpaper.sh \
    && chmod 0644 /usr/share/wallpapers/FirdaOS/firdaos-wallpaper.png \
        /usr/share/firdaos/plasma/org.kde.plasma.kickoff.js \
        /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/firdaos-launcher-icon.js \
    && find /usr/share/icons/hicolor -name 'firdaos-launcher.png' -exec chmod 0644 {} + \
    && for lnf in /usr/share/plasma/look-and-feel/*/contents; do \
        install -D -m 0644 /usr/share/firdaos/plasma/org.kde.plasma.kickoff.js \
            "$lnf/plasmoidsetupscripts/org.kde.plasma.kickoff.js"; \
    done \
    && gtk-update-icon-cache -f -t /usr/share/icons/hicolor

# Autostart entry for the wallpaper script (KDE sessions only, hidden from menus).
RUN printf '%s\n' \
        '[Desktop Entry]' \
        'Type=Application' \
        'Name=FirdaOS default wallpaper' \
        'Comment=Sets the FirdaOS wallpaper once, on the first Plasma login' \
        'Exec=/usr/libexec/firdaos/apply-wallpaper.sh' \
        'OnlyShowIn=KDE;' \
        'NoDisplay=true' \
        'Terminal=false' \
        'X-KDE-autostart-phase=2' \
        > /etc/xdg/autostart/firdaos-apply-wallpaper.desktop

# Default Global Theme: Breeze Dark. The F is light grey, so it needs a dark
# panel to be visible (the stock Breeze theme has a light one). This is only a
# system default: users can still pick another theme in System Settings.
RUN test -d /usr/share/plasma/look-and-feel/org.kde.breezedark.desktop \
    && printf '[KDE]\nLookAndFeelPackage=org.kde.breezedark.desktop\n' > /etc/xdg/kdeglobals \
    && test "$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage)" = "org.kde.breezedark.desktop"

COPY --from=putty /putty-root/usr/ /usr/
COPY --from=packettracer /tmp/squashfs-root/ /opt/pt/

RUN ln -s /opt/pt/AppRun /usr/bin/packettracer \
    && for f in /opt/pt/CiscoPacketTracer*.desktop; do \
        sed -e 's+@EXEC_PATH@+/usr/bin/packettracer+' -e 's+Icon=app+Icon=/opt/pt/app.png+' "$f" \
            > "/usr/share/applications/${f##*/}"; \
    done \
    && update-desktop-database /usr/share/applications

RUN mkdir -p /etc/xdg/fastfetch && cat > /etc/xdg/fastfetch/config.jsonc <<'EOF'
{ "logo": { "source": "/etc/xdg/fastfetch/firdaos.txt", "color": { "1": "blue" } } }
EOF

RUN cat > /etc/xdg/fastfetch/firdaos.txt <<'EOF'
---------------------------------------------###############
--------------------------------------------################
-------------------------------------------#################
------------------------------------------##################
-----------------------------------------###################
----------------------------------------####################
---------------------------------------#####################
--------------------------------------######################
-------------------------------------#######################
--------------------.                   ####################
---------------------      --------##   ####################
---------------------      -------##### ####################
---------------------      -----=###########################
---------------------      ----+############################
---------------------      ---##############################
---------------------      --###### -#######################
---------------------               -#######################
---------------------      #######  -#######################
---------------------      #################################
---------------------      #################################
---------------------      #################################
---------------------      -################################
---------------------       ################################
--------------------.       ################################
--------------------########################################
-------------------#########################################
------------------##########################################
-----------------###########################################
----------------############################################
---------------#############################################
-------------=##############################################
-------------###############################################
-----------#################################################
EOF

# Rebrand os-release in place. Every other field (VERSION_ID, PLATFORM_ID,
# CPE_NAME, ...) stays as shipped by AlmaLinux, because tools such as dnf and
# bootc-image-builder rely on them. LOGO makes "About this System" show the F.
RUN sed -i -e 's/^NAME=.*/NAME="FirdaOS"/' \
           -e 's/^PRETTY_NAME=.*/PRETTY_NAME="FirdaOS"/' \
           -e 's/^LOGO=.*/LOGO="firdaos-launcher"/' \
           /usr/lib/os-release \
    && grep -qx 'NAME="FirdaOS"' /usr/lib/os-release \
    && grep -qx 'LOGO="firdaos-launcher"' /usr/lib/os-release

RUN bootc container lint
