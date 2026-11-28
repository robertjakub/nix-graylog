{
  lib,
  glPlugin,
  fetchurl,
}:
glPlugin rec {
  pname = "telegram-alert";
  pluginName = "graylog-plugin-telegram-notification";
  version = "2.5.0";
  src = fetchurl {
    url = "https://github.com/irgendwr/TelegramAlert/releases/download/v${version}/${pluginName}-${version}.jar";
    hash = "sha256-+1aDDzrBjBZST5apm8BPtsshAQ2xYu9Ww5c/qcX68gw=";
  };
  meta = {
    homepage = "https://github.com/irgendwr/TelegramAlert";
    description = "Telegram notification plugin for Graylog";
    license = lib.licenses.mit;
  };
}
