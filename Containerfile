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

RUN dnf install -y epel-release \
    && crb enable \
    && dnf install -y fastfetch plasma-desktop sddm konsole gtk3 \
    && systemctl enable sddm \
    && dnf clean all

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

RUN cat > /usr/lib/os-release <<'EOF'
NAME="FirdaOS"
ID=almalinux
ID_LIKE="rhel centos fedora"
VERSION_ID="10.1"
PRETTY_NAME="FirdaOS"
EOF

RUN bootc container lint
