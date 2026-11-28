{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  openjdk21_headless,
  buildEnv,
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
    pname = "graylog";
    version = "7.1.12";

    src = fetchurl {
      url = "https://packages.graylog2.org/releases/graylog/graylog-${finalAttrs.version}.tgz";
      hash = "sha256-NIfKPCALWu9TQlzD6sPxzCvtm9sVD2o5fPFeDMZCYL4=";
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

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -r {graylog.jar,bin,plugin} $out
      wrapProgram $out/bin/graylogctl $makeWrapperArgs
      for plugin in ${pluginsDir}/plugin/*; do
        ln -sf "$plugin" $out/plugin/ || true
      done

      runHook postInstall
    '';

    meta = {
      description = "Graylog Open, self-managed log management";
      homepage = "https://www.graylog.org/";
      changelog = "https://github.com/Graylog2/graylog2-server/releases/tag/${finalAttrs.version}";
      sourceProvenance = with lib.sourceTypes; [binaryBytecode];
      license = lib.licenses.sspl;
      mainProgram = "graylogctl";
      platforms = lib.platforms.unix;
    };
  })
