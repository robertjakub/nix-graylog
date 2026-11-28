{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "dnstap";
  pluginName = "graylog-plugin-dnstap";
  version = "1.3.0";
  src = fetchurl {
    url = "https://github.com/alxan0/${pluginName}/releases/download/v${version}/${pluginName}-${version}.jar";
    hash = "sha256-Rqu1y/SkDidKjKg/5vlEVgFxp29apI+DsC3M1p2Hl9Y=";
  };
  meta = {
    homepage = "https://github.com/alxan0/graylog-plugin-dnstap";
    description = "Dnstap input for Graylog: DNS query logs from BIND, Unbound, Knot and others over Frame Streams/TLS";
    license = lib.licenses.mit;
  };
}
