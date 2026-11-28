{
  lib,
  buildGoModule,
  fetchFromGitHub,
  go-task,
  go_1_27,
  ...
}: let
  # short git rev of the release tag (feeds version.commit in the binary)
  gitRev = "f0665fc";
in
  buildGoModule.override {go = go_1_27;} (finalAttrs: {
    pname = "graylog-collector";
    proxyVendor = true;

    version = "0.6.0";

    src = fetchFromGitHub {
      owner = "Graylog2";
      repo = "collector";
      tag = finalAttrs.version;
      hash = "sha256-hrdRacsZrWCnanjrPlfI9l2INAnRZnsYtZOfJbENn7I=";
    };

    vendorHash = "sha256-Ygm5Q8lhYUF0Lu4RhbPzK+WiTR4bxJrtagr8x8yaGmY=";

    nativeBuildInputs = [go-task];

    ldflags = [
      "-s"
      "-X github.com/Graylog2/collector/superv/version.version=${finalAttrs.version}-nixos"
      "-X github.com/Graylog2/collector/superv/version.commit=${gitRev}"
    ];

    postPatch = ''
      substituteInPlace Taskfile.yml --replace-warn "sh: git rev-parse --short HEAD" "${gitRev}"
      substituteInPlace builder/Taskfile.yml --replace-warn "go generate ." "true"
    '';

    buildPhase = ''
      runHook preBuild
      task build
      runHook postBuild
    '';

    overrideModAttrs = (
      _: {
        preBuild = ''
          (cd builder; go mod download)
          mkdir -p dep
          cp ${./godep.mod} dep/go.mod
          (cd dep; go mod download)
        '';
      }
    );

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      install -m 0755 target/graylog-collector $out/bin/graylog-collector
      runHook postInstall
    '';

    meta = {
      description = "Graylog Collector, a lightweight log collector agent";
      homepage = "https://github.com/Graylog2/collector";
      changelog = "https://github.com/Graylog2/collector/releases/tag/${finalAttrs.version}";
      license = lib.licenses.sspl;
      mainProgram = "graylog-collector";
      platforms = lib.platforms.unix;
    };
  })
