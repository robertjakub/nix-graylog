{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "alert-wizard";
  pluginName = "graylog-plugin-alert-wizard";
  version = "7.1.2";
  src = fetchurl {
    url = "https://github.com/airbus-cyber/${pluginName}/releases/download/${version}/${pluginName}-${version}.jar";
    hash = "sha256-L3+ZOD+D0tucCV4ARrDO7JimCjRyQzHXllFKyFoRvQE=";
  };
  meta = {
    homepage = "https://github.com/airbus-cyber/graylog-plugin-alert-wizard";
    description = "Alert Wizard Plugin for Graylog";
    license = lib.licenses.sspl;
  };
}
