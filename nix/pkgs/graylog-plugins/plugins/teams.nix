{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "teams";
  pluginName = "graylog-plugin-teams";
  version = "2.1.0";
  src = fetchurl {
    url = "https://github.com/hidapple/graylog-plugin-teams/releases/download/${version}/${pluginName}-${version}.jar";
    hash = "sha256-61ZPdradzbWYDgdd6++CkyDsDd25nSeBK4PxGA8T0a4=";
  };
  meta = {
    homepage = "https://github.com/hidapple/graylog-plugin-teams";
    description = "Microsoft Teams event notification plugin for Graylog (via MS Workflows)";
    license = lib.licenses.gpl3Only;
  };
}
