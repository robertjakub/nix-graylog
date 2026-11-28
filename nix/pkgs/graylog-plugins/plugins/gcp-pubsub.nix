{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "gcp-pubsub";
  pluginName = "graylog-plugin-gcp-pubsub";
  version = "1.2.0";
  src = fetchurl {
    url = "https://github.com/emkds1729/${pluginName}/releases/download/v${version}/${pluginName}-${version}.jar";
    hash = "sha256-lTICtFKO1IBsOtQIg3qle6w49S1TzGBADoPl1FoN/Lw=";
  };
  meta = {
    homepage = "https://github.com/emkds1729/graylog-plugin-gcp-pubsub";
    description = "GCP Pub/Sub input for Graylog: ingest Google Cloud Logging via Pub/Sub";
    license = lib.licenses.asl20;
  };
}
