# The `{ nixpkgs, system }` argument is captured so every test file can use
# the same eval helper and secret paths without repeating them.
{ nixpkgs
, system
,
}: {
  # eval-only NixOS system: forces the module config without a bootloader
  evalSystem = modules:
    nixpkgs.lib.nixosSystem {
      inherit system modules;
    };

  # secret file paths shared by the service evals
  serverCredentials = {
    passwordSecretFile = "/run/keys/password_secret";
    rootPasswordSha2File = "/run/keys/root_sha2";
    mongodbUriFile = "/run/keys/mongodb_uri";
  };
}
