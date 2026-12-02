{
  inputs,
  ...
}:
{
  flake.modules.homeManager.discord =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Temporary fix for Discord failing to launch on nixpkgs-unstable.
      # Discord's new updater changed its interface; the old nixpkgs patch called
      # disable-breaking-updates.py via --run in the shell wrapper, which now
      # fails and prevents Discord from launching (#587050).
      # The fix passes a patched unwrappedDiscord that uses jq to write
      # disableUpdater/localModulesRoot into build_info.json at build time.
      # Remove once https://github.com/NixOS/nixpkgs/pull/596428 is merged.
      nixpkgs.overlays = [
        (final: prev: {
          discord = prev.discord.override {
            unwrappedDiscord = prev.discord.passthru.unwrappedDiscord.overrideAttrs (old: {
              nativeBuildInputs = old.nativeBuildInputs ++ [ prev.jq ];
              postInstall =
                ''
                  for app in $out/opt/*/; do
                    jq --arg root "''${app}modules" \
                      '. + { disableUpdater: true, localModulesRoot: $root }' \
                      "$app/resources/build_info.json" > build_info.json
                    install -m444 build_info.json "$app/resources/build_info.json"
                  done
                ''
                + (old.postInstall or "");
            });
          };
        })
      ];

      home.packages = with pkgs; [ discord ];
    };

  flake.modules.homeManager.nix-toolbox =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      home.packages = [
        (lib.hiPrio (
          pkgs.runCommand "discord-desktop-modify" { } ''
            mkdir -p $out/share/applications
            substitute ${pkgs.discord}/share/applications/discord.desktop $out/share/applications/discord.desktop \
              --replace-fail "Exec=Discord" "Exec=toolbox run --container ${config.programs.nixToolbox.containerName} discord"
          ''
        ))
      ];
    };
}
