# ~/.dotfiles/nix/darwin/home.nix
{
  config,
  pkgs,
  username,
  lib,
  ...
}:
let
  neovim-013 = pkgs.neovim-unwrapped.overrideAttrs (old: rec {
    version = "0.13.0";
    doCheck = false;
    src = pkgs.fetchFromGitHub {
      owner = "neovim";
      repo = "neovim";
      tag = "v${version}";
      hash = "sha256-eV7Ur/mQdD7X5rk3MNDKn+If/b/e72tuX1P+AM25z6I=";
    };
  });
  nvim = pkgs.wrapNeovim neovim-013 { };
in
{
  home.username = "brightowl";
  home.homeDirectory = "/Users/brightowl";
  home.stateVersion = "23.11";

  programs.home-manager.enable = true;

  # programs.direnv = {
  #   enable = true;
  #   enableZshIntegration = true;
  #   nix-direnv.enable = true;
  # };

  programs.git = {
    enable = true;
    settings = {
      url = {
        "ssh://git@github.com/" = {
          insteadOf = "https://github.com/";
        };
      };
    };
  };

  home.file =
    let
      dotfiles_dir = "${config.home.homeDirectory}/.dotfiles";
      dotfiles = path: config.lib.file.mkOutOfStoreSymlink "${dotfiles_dir}/${path}";
      from_home = path: config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/${path}";

      # Makes bearable symlinking many (but not all) items with identical basenames (generally relative paths!).
      # e.g. "${symPrefix}/${basename}".source = config.lib.file.mkOutOfStoreSymlink "${targetPrefix}/${basename}"
      outOfStoreLinks =
        symPrefix: targetPrefix: relPaths:
        builtins.listToAttrs (
          map (relPath: {
            name = "${symPrefix}/${relPath}";
            value.source = config.lib.file.mkOutOfStoreSymlink "${targetPrefix}/${relPath}";
          }) relPaths
        );

      # For each base in bases:
      #   Creates: symlink at "${symPrefix}/${base}${suffix}"
      #   Points to: "${targetPrefix}/${base}"
      affixLinks =
        symPrefix: targetPrefix: options: basenames:
        let
          symSuffix = options.sym_suffix or ""; # symPrefix = options.sym_prefix or ""; WIP ..
        in
        builtins.listToAttrs (
          map (basename: {
            name = "${symPrefix}/${basename}${symSuffix}";
            value.source = config.lib.file.mkOutOfStoreSymlink "${targetPrefix}/${basename}";
          }) basenames
        );

      # #useful for converting a newline separated txt file into a nix list of quoted elements
      # fileToList = file: lib.filter (s: s != "") (lib.splitString "\n" (builtins.readFile file));

      # filter out comments; using pipe syntax to make all the nesting easer to read
      fileToList =
        file:
        lib.pipe file [
          builtins.readFile
          (lib.splitString "\n")
          (map (l: lib.head (lib.splitString "#" l)))
          (lib.filter (s: s != ""))
          (map lib.trim)
        ];

    in
    {
      # ".local/bin/teal-language-server".source = from_home "/.luarocks/bin/teal-language-server"; #might remove along with ~/teal-language-server/ and ~/.dotfiles/dev/lua
      ".config/zsh-abbr".source = dotfiles "/zsh/zsh-abbr";
      ".config/nix-darwin".source = dotfiles "/nix/darwin";
      ".wezterm.lua".source = dotfiles "/wezterm/config.lua";
      ".config/nvim".source = dotfiles "/nvim/lazyvim";
      ".hammerspoon".source = dotfiles "/hammerspoon";
      ".shell_functions.sh".source = dotfiles "/zsh/shell_functions.sh";
      ".tmux.conf".source = dotfiles "/tmux/tmux.conf";
      ".zsh_plugins.txt".source = dotfiles "/zsh/zsh_plugins.txt";
      ".zshrc".source = dotfiles "/zsh/zshrc";
      ".zshenv".source = dotfiles "/zsh/zshenv";
      "dev/dictate/streaming/test_ws.py".source = dotfiles "bin/streaming/test_ws.py";

      "/Library/Application Support/com.mitchellh.ghostty/config".source = dotfiles "/ghostty/config";
      # ".doom.d/init.el".source = dotfiles "/doom/init.el";
      # ".doom.d/config.el".source = dotfiles "/doom/config.el";
      # ".doom.d/packages.el".source = dotfiles "/doom/packages.el";
      "translate-romance-languages".source = dotfiles "/misc_projects/translate-romance-languages";
    }

    // (outOfStoreLinks ".local/" "${dotfiles_dir}/" [
      "bin/recent"
      # "bin/phonon-server"
      "bin/dictate"
      "bin/yt-txt"
      "bin/bat"
      "bin/fzf" # added a default binding for refresh, which currently wezterm targets during theme toggle
      "bin/fzf-preview" # useful default --preview string for the wrapped fzf
    ])
    // (outOfStoreLinks ".config/" "${dotfiles_dir}/" [
      "doom"
      "ghostty"
      "iterm2"
      "nix"
      # "nvim"
      "s"
      "yazi"
      "zsh/aliases.zsh"
      "zsh/bindkeys.zsh"
      "zsh/constants.zsh"
      "zsh/completions.zsh"
      "zsh/preferences.zsh"
      "zsh/terminal_styling.zsh"
      # "after_compinit.zsh"
      # "fast_compinit.zsh"
    ]);

  #NOTE: no longer using ghostty, so this is not needed
  # // (affixLinks ".dotfiles/ghostty/themes"
  #   "/Applications/Ghostty.app/Contents/Resources/ghostty/themes/"
  #   { sym_suffix = ".light"; }
  #   (fileToList ../../ghostty/ghostty-themes-light)
  # )
  # // (affixLinks ".dotfiles/ghostty/themes"
  #   "/Applications/Ghostty.app/Contents/Resources/ghostty/themes/"
  #   { sym_suffix = ".dark"; }
  #   (fileToList ../../ghostty/ghostty-themes-dark)
  # );

  home.packages =
    let
      # Helper function: 'pkg.meta.broken' is overridden to allow broken package
      unbreak =
        pkg:
        pkg.overrideAttrs (oldAttrs: {
          meta.broken = false;
        });

      cli = [
        pkgs.bat
        pkgs.coreutils
        pkgs.eza
        pkgs.fd
        pkgs.fzf
        pkgs.rename
        pkgs.ripgrep
        pkgs.ripgrep-all
        pkgs.trash-cli
        pkgs.tree
        (unbreak pkgs.jp2a)
        # pkgs.jq
        # pkgs.yq
      ];

      dev_tools = [
        pkgs.gh
        pkgs.git
        # pkgs.lua54Packages.luarocks
        # pkgs.lua5_4
        # pkgs.lua54Packages.luasocket
        pkgs.htmlq
        # pkgs.math-preview # instead of 'npm install -g git+https://gitlab.com/matsievskiysv/math-preview' and change npm prefix .. due to nix immutability
        # pkgs.neovim
        nvim
        pkgs.nixfmt
        pkgs.nodejs_22 # when trying to open tl files in nvim its complaining i dont have node
        # pkgs.pnpm
        # pkgs.nodejs
        # pkgs.pandoc
        # pkgs.shellcheck
        pkgs.shfmt
        # pkgs.helix
        (pkgs.python3.withPackages (
          ps: with ps; [
            fastapi
            sacremoses
            sentencepiece
            torch
            transformers
            uvicorn
            langdetect
            fasttext
          ]
        ))
        pkgs.tree-sitter
        pkgs.uv
        pkgs.ruff

      ];

      file_system = [ pkgs.fswatch ];

      pdf_and_document = [
        pkgs.chafa
        # pkgs.poppler #not needed when moved from flake.nix to home.nix?
        pkgs.poppler-utils
        # pkgs.viu
      ];

      terminal_and_shell_enhancements = [
        pkgs.antidote
        pkgs.carapace
        pkgs.difftastic
        pkgs.fastfetch
        pkgs.hyperfine
        # pkgs.ghostty ## isnt supported??
        # pkgs.iterm2
        pkgs.kitty
        # pkgs.tmux
        pkgs.tldr
        pkgs.yazi
      ];
    in
    cli ++ dev_tools ++ file_system ++ pdf_and_document ++ terminal_and_shell_enhancements;

  # home.sessionVariables =
  #   {
  #   };
  #
  # home.sessionPath = [
  # ];

  #updates nix block in zshenv (~/.dotfiles/zsh/.zshenv) if 'nixBlock' has been changed or is stale (pkgs update)
  home.activation.conditionallyMutateZshenv =
    let
      startMarker = "# ═══════════════════════ NIX-MANAGED-BLOCK-START  ═══════════════════════";
      endMarker = "# ═══════════════════════ NIX-MANAGED-BLOCK-END  ═══════════════════════";
      outputFile = "${config.home.homeDirectory}/.dotfiles/zsh/zshenv";
      nixBlock = ''
        ${startMarker}
        export PKGS_ANTIDOTE=${pkgs.antidote}
        export PKGS_NVIM=${nvim}
        ${endMarker}
      '';
    in
    lib.hm.dag.entryBefore [ "linkGeneration" ] /* bash */ ''
      CURRENT_BLOCK=$(sed -n '/^${startMarker}$/,/^${endMarker}$/p' "${outputFile}" 2>/dev/null || true)

      read -r -d "" DESIRED_BLOCK << 'NIXBLOCK' || true
      ${nixBlock}
      NIXBLOCK

      if [[ "$CURRENT_BLOCK" != "$DESIRED_BLOCK" ]]; then
        TMP=$(mktemp /tmp/zshenv_nix_block.XXXXXX)
        printf '%s\n\n' "$DESIRED_BLOCK" > "$TMP"

        
        if [[ -f "${outputFile}" ]]; then
          sed '/^${startMarker}$/,/^${endMarker}$/d' "${outputFile}" | \
          grep -v '^export PKGS_' >> "$TMP" 2>/dev/null || true
        fi

        $DRY_RUN_CMD mv "$TMP" "${outputFile}"
        run echo "Updated Nix-managed block in ${outputFile}"
      fi
    '';
}
