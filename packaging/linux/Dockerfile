# Install test tools before the build. CI runs the checkout with networking disabled.
FROM swift:6.4.4-noble@sha256:bebbd782deedca01bba833c13bc9c59fdedfe021d6ef297d257e2ea316998a64
RUN sed -i 's|^URIs: http://|URIs: https://|' /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get -o Acquire::Retries=2 update \
    && DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=2 install -y --no-install-recommends \
    cmake ninja-build pkg-config qt6-base-dev qt6-base-dev-tools qt6-wayland libudev-dev \
    dbus dbus-x11 desktop-file-utils fonts-dejavu-core adwaita-icon-theme xvfb xauth weston \
    python3-dbus python3-gi python3-xlib gir1.2-glib-2.0 \
    && rm -rf /var/lib/apt/lists/*
