{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  openjdk21_headless,
  buildEnv,
  chromium,
  chromedriver,
  udev,
  systemd,
  plugins ? [],
}: let
  pluginsDir = buildEnv {
    name = "graylog-plugins";
    paths = plugins;
  };
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "graylog-enterprise";
    version = "7.1.12";

    src = fetchurl {
      url = "https://packages.graylog2.org/releases/graylog-enterprise/graylog-enterprise-${finalAttrs.version}.tgz";
      hash = "sha256-nyaaBrBM2CDc9C9u4pVTK03WdHMxlyZKwdfoVKkszpc=";
    };

    dontBuild = true;
    nativeBuildInputs = [makeWrapper];

    makeWrapperArgs =
      [
        "--set-default JAVA_HOME ${openjdk21_headless}"
        "--set-default JAVA_CMD $JAVA_HOME/bin/java"
      ]
      ++ lib.optionals stdenv.hostPlatform.isLinux [
        "--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [systemd]}"
        "--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [udev]}"
      ];

    installPhase =
      ''
        runHook preInstall

        mkdir -p $out
        cp -r {graylog.jar,plugin} $out

        mkdir -p $out/bin
        install -m 0555 bin/graylogctl $out/bin
        wrapProgram $out/bin/graylogctl $makeWrapperArgs
        install -m 0555 bin/chromedriver_start.sh $out/bin

        for plugin in ${pluginsDir}/plugin/*; do
          ln -sf "$plugin" $out/plugin/ || true
        done

        runHook postInstall
      ''
      # the bundled chromedriver/headless_shell are Linux ELF binaries built
      # against a foreign chromium — use the nixpkgs (version-matched) pair on
      # Linux; nixpkgs has no darwin chromium, so reports stay Linux-only
      + lib.optionalString stdenv.hostPlatform.isLinux (
        let
          arch =
            if stdenv.hostPlatform.isx86_64
            then "amd64"
            else "arm64";
        in ''
          ln -sf ${chromedriver}/bin/chromedriver $out/bin/chromedriver_${arch}
          makeWrapper ${chromium}/bin/chromium $out/bin/headless_shell_${arch} --add-flags --headless
        ''
      );

    meta = {
      description = "Graylog Enterprise, self-managed log management";
      homepage = "https://www.graylog.org/";
      sourceProvenance = with lib.sourceTypes; [binaryBytecode];
      license = lib.licenses.unfree;
      mainProgram = "graylogctl";
      platforms = lib.platforms.unix;
    };
  })
