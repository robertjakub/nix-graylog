{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "correlation-count";
  pluginName = "graylog-plugin-correlation-count";
  version = "7.1.2";
  src = fetchurl {
    url = "https://github.com/airbus-cyber/${pluginName}/releases/download/${version}/${pluginName}-${version}.jar";
    hash = "sha256-kJVri+ioq8/KXh0Ay4r4EoWeL1QsT5H+MJKw1QVPjmM=";
  };
  meta = {
    homepage = "https://github.com/airbus-cyber/graylog-plugin-correlation-count";
    description = "Correlation Count Plugin for Graylog";
    license = lib.licenses.sspl;
  };
}
