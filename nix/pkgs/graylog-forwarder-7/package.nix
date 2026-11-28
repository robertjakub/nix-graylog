{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  openjdk21_headless,
  udev,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "graylog-forwarder";
  version = "7.8";

  src = fetchurl {
    url = "https://downloads.graylog.org/releases/cloud/forwarder/${finalAttrs.version}/graylog-forwarder-${finalAttrs.version}-bin.tar.gz";
    hash = "sha256-wDc+io6OnPLebfdotJXln9z4MSxa//Xqu/SPRrLz5xk=";
  };

  dontBuild = true;
  sourceRoot = ".";

  nativeBuildInputs = [makeWrapper];

  makeWrapperArgs =
    [
      "--set-default JAVA_HOME ${openjdk21_headless}"
      "--set JAVA_CMD $JAVA_HOME/bin/java"
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      "--prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [udev]}"
    ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin
    cp -r forwarder.jar $out
    install -m 0555 bin/graylog-forwarder $out/bin
    wrapProgram $out/bin/graylog-forwarder $makeWrapperArgs

    runHook postInstall
  '';

  meta = {
    description = "Graylog Forwarder, a standalone agent that sends log data to a Graylog cluster";
    homepage = "https://www.graylog.org/";
    sourceProvenance = with lib.sourceTypes; [binaryBytecode];
    license = lib.licenses.unfree;
    mainProgram = "graylog-forwarder";
    platforms = lib.platforms.unix;
  };
})
