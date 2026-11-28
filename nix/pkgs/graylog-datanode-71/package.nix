{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  openjdk21_headless,
  stdenvNoCC,
  coreutils,
  gnugrep,
}: let
  version = "7.1.12";
  opensearchVersion = "2.19.5";

  hashes = {
    "x86_64-linux" = "sha256-HF6UbdX9MShH29cgVxDrfjM4+G5cbxpNS2BBMOG7n9o=";
    "aarch64-linux" = "sha256-oAYxUV9PBbE8yzRymBI/Evk22NmyNhBb62XcCGn3xKU=";
  };

  currentSystem = stdenv.hostPlatform.system;

  graylogDatanodeArchs = {
    "x86_64-linux" = "linux-x64";
    "aarch64-linux" = "linux-aarch64";
  };
  gdArch = graylogDatanodeArchs.${currentSystem} or (throw "Unsupported system: ${currentSystem}");

  src = fetchurl {
    url = "https://downloads.graylog.org/releases/graylog-datanode/graylog-datanode-${version}-${gdArch}.tgz";
    hash = hashes.${currentSystem} or (throw "Unsupported system: ${currentSystem}");
  };

  opensearchDist = "opensearch-${opensearchVersion}-${gdArch}";

  opensearch = stdenvNoCC.mkDerivation (finalAttrs: {
    version = opensearchVersion;
    inherit src;
    pname = "graylog-datanode-opensearch";
    sourceRoot = "graylog-datanode-${version}-${gdArch}/dist/${opensearchDist}";
    dontConfigure = true;

    nativeBuildInputs = [
      makeWrapper
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -R bin config lib modules plugins $out

      substituteInPlace $out/bin/opensearch \
        --replace 'bin/opensearch-keystore' "$out/bin/opensearch-keystore"

      wrapProgram $out/bin/opensearch \
        --prefix PATH : "${
        lib.makeBinPath [
          gnugrep
          coreutils
        ]
      }" \
        --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [stdenv.cc.cc]
      }:$out/plugins/opensearch-knn/lib/" \
        --set OPENSEARCH_JAVA_HOME "${openjdk21_headless}"

      wrapProgram $out/bin/opensearch-plugin --set OPENSEARCH_JAVA_HOME "${openjdk21_headless}"
      wrapProgram $out/bin/opensearch-cli --set OPENSEARCH_JAVA_HOME "${openjdk21_headless}"

      runHook postInstall
    '';

    meta = {
      description = "OpenSearch distribution vendored by Graylog DataNode";
      license = lib.licenses.asl20;
    };
  });
in
  stdenv.mkDerivation (finalAttrs: {
    inherit version src;
    pname = "graylog-datanode";

    dontBuild = true;
    nativeBuildInputs = [makeWrapper];

    makeWrapperArgs = [
      "--set-default JAVA_HOME ${openjdk21_headless}"
      "--set-default JAVA_CMD $JAVA_HOME/bin/java"
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -r {graylog-datanode.jar,bin,lib,config} $out
      wrapProgram $out/bin/graylog-datanode $makeWrapperArgs
      mkdir -p $out/dist
      ln -sf ${opensearch} $out/dist/${opensearchDist}

      runHook postInstall
    '';

    meta = {
      description = "Graylog DataNode, bundled OpenSearch data node for Graylog";
      homepage = "https://www.graylog.org/";
      sourceProvenance = with lib.sourceTypes; [binaryBytecode];
      license = lib.licenses.sspl;
      mainProgram = "graylog-datanode";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    };
  })
