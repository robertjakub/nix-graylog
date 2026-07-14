{
  lib,
  buildGoModule,
  fetchFromGitHub,
  ...
}:
buildGoModule (finalAttrs: {
  pname = "graylog-sidecar";
  version = "1.5.6";

  src = fetchFromGitHub {
    owner = "Graylog2";
    repo = "collector-sidecar";
    tag = finalAttrs.version;
    hash = "sha256-dKnvpjWToeZWVkFvfIjTC+vDtjTcMpeUXDC93E+PG0Y=";
  };

  vendorHash = "sha256-7Ok7wgh/KC6/1/VnXPwRh1hD3Zu+hDVdQBq5Ck+HYP4=";

  ldflags = [
    # gitrev/version req'd for a connectivity with Graylog-server
    "-X github.com/Graylog2/collector-sidecar/common.GitRevision=f680afe"
    "-X github.com/Graylog2/collector-sidecar/common.CollectorVersion=${finalAttrs.version}"
    "-X github.com/Graylog2/collector-sidecar/common.CollectorVersionSuffix=-nixos"
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    install -m 0755 ../go/bin/collector-sidecar $out/bin/graylog-sidecar
    install -m 0755 ../go/bin/benchmarks $out/bin/graylog-sidecar-benchmarks
    runHook postInstall
  '';

  meta = {
    description = "Graylog Sidecar";
    homepage = "https://github.com/Graylog2/collector-sidecar";
    changelog = "https://github.com/Graylog2/collector-sidecar/releases/tag/v${finalAttrs.version}";
    mainProgram = "graylog-sidecar";
    license = lib.licenses.sspl;
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
