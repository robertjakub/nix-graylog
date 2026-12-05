{
  lib,
  buildGoModule,
  fetchFromGitHub,
  go_1_27,
  libpcap,
  versionCheckHook,
  ...
}: let
  version = "9.5.7";

  # one source fetch for the whole suite: every beat is a subpackage of the
  # elastic/beats monorepo and shares the same (proxy-)vendored module tree
  src = fetchFromGitHub {
    owner = "elastic";
    repo = "beats";
    tag = "v${version}";
    hash = "sha256-CHhVHYiEUt8Asng2yCOp4n1hkaF63ytXihc+a9iGTMA=";
  };

  vendorHash = "sha256-cu08kk97qLnppvP6TP87xEOrc8wG15OX50BzcEAzHVY=";

  mkBeat = beat:
    buildGoModule.override {go = go_1_27;} (finalAttrs: {
      pname = beat;
      inherit version src vendorHash;

      # darwin/linux vendor hash mismatch
      proxyVendor = true;

      subPackages = [beat];

      # packetbeat sniffs via libpcap (cgo)
      buildInputs = lib.optional (beat == "packetbeat") libpcap;

      nativeInstallCheckInputs = [versionCheckHook];
      versionCheckProgramArg = "version";
      doInstallCheck = true;

      meta = {
        description =
          {
            filebeat = "Filebeat, a shipper that tails and forwards log files";
            metricbeat = "Metricbeat, a shipper for metrics from systems and services";
            auditbeat = "Auditbeat, a shipper for auditd and system audit events";
            heartbeat = "Heartbeat, a lightweight uptime monitor that ships availability data";
            packetbeat = "Packetbeat, a network packet analyzer that ships flow data";
          }
          .${
            beat
          };
        homepage = "https://github.com/elastic/beats";
        changelog = "https://www.elastic.co/guide/en/beats/libbeat/${lib.versions.majorMinor finalAttrs.version}/release-notes-${finalAttrs.version}.html";
        license = lib.licenses.asl20;
        mainProgram = beat;
        platforms = lib.platforms.unix;
      };
    });
in {
  # versioned attr names (the flake aliases filebeat = filebeat_9)
  filebeat_9 = mkBeat "filebeat";
  metricbeat_9 = mkBeat "metricbeat";
  auditbeat_9 = mkBeat "auditbeat";
  heartbeat_9 = mkBeat "heartbeat";
  packetbeat_9 = mkBeat "packetbeat";
}
