{ config, pkgs, ... }:

let
  configDir = "${config.home.homeDirectory}/config";
  link = path: { source = config.lib.file.mkOutOfStoreSymlink "${configDir}/${path}"; };

  # Not in nixpkgs; upstream release binary. `typepper upgrade` cannot write the
  # store: bump version + hash here instead.
  typepper = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "typepper";
    version = "0.6.0";
    src = pkgs.fetchurl {
      url = "https://github.com/leodiegues/typepper/releases/download/v${version}/typepper-aarch64-apple-darwin.tar.xz";
      hash = "sha256-kQK3y2Omdz0R6U5rboQIXpM+PXlFwPDmFtFObaDc7n4=";
    };
    installPhase = "install -Dm755 typepper $out/bin/typepper";
  };
in
{
  home.stateVersion = "24.05";

  # The Sunday system GC runs as root and never expires these generations
  services.home-manager.autoExpire = {
    enable = true;
    frequency = "weekly";
    timestamp = "-7 days";
  };

  home.packages = with pkgs; [
    # Rust
    bacon cargo-nextest cargo-release cargo-wizard git-cliff lld

    # Misc
    aoc-cli
    typepper
  ];

  home.file = {
    # Shell & prompt
    ".zshrc" = link "zsh/.zshrc";
    ".config/starship.toml" = link "starship/.config/starship.toml";

    # Terminal & editor
    ".config/ghostty" = link "ghostty/.config/ghostty";
    ".config/nvim" = link "nvim/.config/nvim";
    ".config/zed/settings.json" = link "zed/.config/zed/settings.json";

    # Git
    ".gitconfig" = link "git/.gitconfig";
    ".local/bin/git-wt" = link "git/.local/bin/git-wt";

    # Window management
    ".hammerspoon" = link "hammerspoon/.hammerspoon";
    # OmniWM 0.9+ reads Luau. Settings-window changes go through this symlink into the repo.
    ".config/omniwm/settings.luau" = link "omniwm/.config/omniwm/settings.luau";
    # OmniShell: only user files; OmniWM manages default/, omniwm.d.luau and .backups/ beside them.
    ".config/omniwm/shell/shell.luau" = link "omniwm/.config/omniwm/shell/shell.luau";
    ".config/omniwm/shell/lib" = link "omniwm/.config/omniwm/shell/lib";
    ".config/omniwm/shell/widgets" = link "omniwm/.config/omniwm/shell/widgets";

    # TUI tools
    ".config/superfile/config.toml" = link "superfile/.config/superfile/config.toml";
    ".config/superfile/hotkeys.toml" = link "superfile/.config/superfile/hotkeys.toml";
    ".config/lazygit/config.yml" = link "lazygit/.config/lazygit/config.yml";
    ".config/k9s" = link "k9s/.config/k9s";

    # AI tools
    ".claude/settings.json" = link "claude/.claude/settings.json";
    ".claude/agents" = link "claude/.claude/agents";
    ".claude/output-styles" = link "claude/.claude/output-styles";
    ".claude/commands" = link "claude/.claude/commands";
    ".claude/CLAUDE.md" = link "claude/.claude/CLAUDE.md";
    ".claude/statusline.sh" = link "claude/.claude/statusline.sh";
    ".claude/keybindings.json" = link "claude/.claude/keybindings.json";
    # Linked per-file so ~/.claude/themes stays writable for the in-app editor.
    ".claude/themes/tokyonight-night.json" =
      link "claude/.claude/themes/tokyonight-night.json";
    ".config/herdr/config.toml" = link "herdr/.config/herdr/config.toml";
    # `colima start` rewrites this file through the symlink into the repo.
    ".config/colima/default/colima.yaml" = link "colima/.config/colima/default/colima.yaml";

    # Inline configs
    ".config/pycodestyle".text = ''
      [pycodestyle]
      max-line-length = 160
      ignore = E203, W503
    '';
  };

  # Per-app macOS menu shortcut overrides. Ghostty: move the native-tab
  # shortcuts off ctrl+tab to keep the key free for the terminal.
  targets.darwin.defaults."com.mitchellh.ghostty".NSUserKeyEquivalents = {
    "Hide Ghostty" = "@$h";
    "Show Next Tab" = "@~^$n";
    "Show Previous Tab" = "@~^$p";
  };
}
