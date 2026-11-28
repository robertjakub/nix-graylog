{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "logging-alert";
  pluginName = "graylog-plugin-logging-alert";
  version = "7.1.3";
  src = fetchurl {
    url = "https://github.com/airbus-cyber/${pluginName}/releases/download/${version}/${pluginName}-${version}.jar";
    hash = "sha256-4rhMyHaQkk2dZAIMZEWN7EWjKBEOx8sm7ywdWLhZvOM=";
  };
  meta = {
    homepage = "https://github.com/airbus-cyber/graylog-plugin-logging-alert";
    description = "Logging Alert Plugin for Graylog";
    license = lib.licenses.sspl;
  };
}
