{
  lib,
  stdenv,
  unzip,
  fetchurl,
  graylogPackage,
}: let
  glPlugin = a @ {
    pluginName,
    version,
    installPhase ? ''
      runHook preInstall
      mkdir -p $out/plugin
      cp $src $out/plugin/${pluginName}-${version}.jar
      runHook postInstall
    '',
    ...
  }:
    stdenv.mkDerivation (
      a
      // {
        pname = "graylog-plugin-${a.pname}";
        inherit installPhase;
        dontUnpack = true;
        nativeBuildInputs = [unzip];
        meta =
          a.meta
          // {
            platforms = graylogPackage.meta.platforms;
            sourceProvenance = with lib.sourceTypes; [binaryBytecode];
          };
      }
    );

  files = lib.filterAttrs (
    _name: type: type == "regular" && lib.hasSuffix ".nix" _name
  ) (builtins.readDir ./plugins);

  graylogPlugins =
    lib.mapAttrs' (
      name: _:
        lib.nameValuePair (lib.removeSuffix ".nix" name) (
          import (./plugins + "/${name}") {inherit lib glPlugin fetchurl;}
        )
    )
    files;
in
  graylogPlugins
