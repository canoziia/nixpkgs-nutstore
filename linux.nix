{
  stdenv,
  lib,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  # Runtime dependencies
  glib,
  gtk3,
  libnotify,
  libappindicator-gtk3,
  webkitgtk_4_1,
  cairo,
  pango,
  gdk-pixbuf,
  at-spi2-core,
  libglvnd,
  libGLU,
  # Python
  python3,
  gobject-introspection,
  # JRE native deps
  zlib,
  libx11,
  libxext,
  libxrender,
  libxtst,
  libxi,
  libxcomposite,
  libxfixes,
  libxdamage,
  libxrandr,
  libxcursor,
  libxinerama,
  alsa-lib,
  fontconfig,
  freetype,
  # Parameters from package.nix
  pname,
  version,
  url,
  hash,
  meta,
  passthru,
}:
let
  src = fetchurl { inherit url hash; };

  pythonEnv = python3.withPackages (ps: [
    ps.pygobject3
  ]);

  # All libraries needed by the bundled JRE and SWT at runtime.
  # SWT native libraries (libswt-pi3-gtk, libswt-webkit-gtk, etc.) are
  # extracted from the jar at runtime and loaded via dlopen(), so they
  # need these libraries to be findable via LD_LIBRARY_PATH.
  runtimeLibs = [
    gtk3
    glib
    cairo
    pango
    gdk-pixbuf
    at-spi2-core
    libglvnd
    libGLU
    libnotify
    libappindicator-gtk3
    webkitgtk_4_1
    zlib
    libx11
    libxext
    libxrender
    libxtst
    libxi
    libxcomposite
    libxfixes
    libxdamage
    libxrandr
    libxcursor
    libxinerama
    alsa-lib
    fontconfig
    freetype
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  inherit pname version src meta passthru;

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
    gobject-introspection
  ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    mkdir -p source
    tar xzf $src -C source
  '';

  installPhase = ''
    runHook preInstall

    # Install the distribution files
    mkdir -p $out/opt/nutstore
    cp -r source/* $out/opt/nutstore/

    # Install icons
    install -Dm644 source/app-icon/nutstore.png $out/share/icons/hicolor/512x512/apps/nutstore.png

    # Create desktop files
    mkdir -p $out/share/applications
    cat > $out/share/applications/nutstore.desktop << EOF
    [Desktop Entry]
    Encoding=UTF-8
    Type=Application
    Terminal=false
    Icon=nutstore
    Exec=nutstore
    StartupWMClass=Nutstore
    Name=Nutstore
    Name[zh_CN]=坚果云
    Comment=Data Sync, Sharing, Backup
    Comment[zh_CN]=数据同步,共享和备份
    Categories=Network;Application;
    EOF

    # Create autostart desktop entry
    mkdir -p $out/etc/xdg/autostart
    cat > $out/etc/xdg/autostart/nutstore-daemon.desktop << EOF
    [Desktop Entry]
    Encoding=UTF-8
    Type=Application
    Terminal=false
    Icon=nutstore
    Exec=nutstore
    Name=Nutstore
    Name[zh_CN]=坚果云
    StartupWMClass=Nutstore
    Comment=AutoStart Nutstore
    Comment[zh_CN]=自动启动坚果云
    EOF

    # Create the launcher script
    mkdir -p $out/bin
    cat > $out/bin/nutstore << 'LAUNCHER'
    #!/usr/bin/env bash
    # Nutstore launcher for NixOS
    # Sets up the necessary environment and launches the Python daemon

    DIST_DIR="@out@/opt/nutstore"

    # Ensure user data directory exists
    mkdir -p "$HOME/.nutstore"

    # Link the distribution if not already present or if version changed
    if [ ! -L "$HOME/.nutstore/dist" ] || [ "$(readlink "$HOME/.nutstore/dist")" != "$DIST_DIR" ]; then
      rm -rf "$HOME/.nutstore/dist"
      ln -sf "$DIST_DIR" "$HOME/.nutstore/dist"
    fi

    exec @pythonEnv@/bin/python3 "$DIST_DIR/bin/nutstore-pydaemon.py" "$@"
    LAUNCHER

    chmod +x $out/bin/nutstore
    substituteInPlace $out/bin/nutstore \
      --replace-fail '@out@' "$out" \
      --replace-fail '@pythonEnv@' "${pythonEnv}"

    # Fix Python shebangs to point to our wrapped python
    for f in $out/opt/nutstore/bin/*.py; do
      substituteInPlace "$f" \
        --replace-quiet '#!/usr/bin/env python3' '#!${pythonEnv}/bin/python3' \
        --replace-quiet '#!/usr/bin/python3' '#!${pythonEnv}/bin/python3' \
        --replace-quiet '#!/usr/bin/env python' '#!${pythonEnv}/bin/python3'
    done

    runHook postInstall
  '';

  # The bundled JRE has its own ld-linux, we need autoPatchelfHook to fix it
  # but some bundled libs may conflict, so we set this
  autoPatchelfIgnoreMissingDeps = [
    "libjvm.so"
  ];

  # Wrap the main binary with necessary environment
  preFixup = ''
    gappsWrapperArgs+=(
      --prefix GI_TYPELIB_PATH : "$GI_TYPELIB_PATH"
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"
    )

    # Wrap the launcher script
    wrapProgram $out/bin/nutstore \
      "''${gappsWrapperArgs[@]}"
  '';
}
