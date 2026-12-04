{
  lib,
  _config,
  pkgs,
  sops-nix,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  homeDirectory = "/${if isDarwin then "Users" else "home"}/andersns";
in
{
  programs = {
    home-manager.enable = true;

    starship.enable = true;
    zoxide.enable = true;
    bottom.enable = true;

    yazi = {
      enable = true;
      enableZshIntegration = true;
    };

    zsh = {
      enable = true;
      enableCompletion = true;
      syntaxHighlighting.enable = true;
      autosuggestion.enable = true;

      initContent = ''
        source $HOME/.aliases

        if [[ -n "$SOPS_SECRETS_DIR" ]]; then
          export api_token=$(<"$SOPS_SECRETS_DIR/api_token")
        fi
      '';
      zplug = {
        enable = true;
        plugins = [
          # { name = "zsh-users/zsh-autosuggestions"; }
          { name = "unixorn/fzf-zsh-plugin"; }
          # { name = "zsh-users/zsh-syntax-highlighting"; }
          { name = "wfxr/forgit"; }
        ];
      };
      envExtra = ''
        export FZF_DEFAULT_COMMAND="rg --files --no-ignore-vcs --hidden"

        export PATH="$HOME/.tmuxifier/bin:$PATH"
        export PATH="$PATH:~/scripts/"
        export PATH="$HOME/.cargo/bin:$PATH"
        export PATH="$HOME/Library/Python/3.9/bin:$PATH"
        export PATH="$HOME/.local/bin:$PATH"
        export GOPATH="$HOME/go"
        export PATH="$PATH:/usr/local/go/bin:$GOPATH/bin"
        export PATH="$PATH:/usr/local/share/dotnet"
        export PATH="$PATH:/usr/local/share/dotnet"
        export PATH="$PATH:/Users/andersns/.dotnet"
        export PATH="$PATH:/home/andersns/.dotnet"
        export PATH="$PATH:/Users/andersns/.dotnet/tools"
        export PATH="$PATH:/home/andersns/.dotnet/tools"

        export PATH="$PATH:$ZPLUG_HOME/repos/wfxr/forgit/bin"
        export PATH="$PATH:$HOME/.cache/npm/global/bin"
        export PATH="$HOME/.bun/bin:$PATH"
        export PATH="$HOME/.opencode/bin:$PATH"
        export FORGIT_LOG_FORMAT="%C(auto)%h%d %s %C(cyan)%C(dim)%cr%Creset"

        export EDITOR="nvim"
        export XDG_CONFIG_HOME="$HOME/.config"
        # bindkey "ç" fzf-cd-widget
        export WALK_EDITOR=nvim
        ${
          if isDarwin then
            ''

              # In zshenv (not just .zshrc) so non-interactive shells, e.g. commands Rex
              # launches in panes, also find Homebrew tools like git-lfs.
              [[ -x /opt/homebrew/bin/brew ]] && eval "$(/opt/homebrew/bin/brew shellenv zsh)"

              export DOCKER_HOST=unix:///$HOME/.config/colima/default/docker.sock
              export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock
              # export TESTCONTAINERS_HOST_OVERRIDE=$(colima ls -j | jq -r '.address')
            ''
          else
            ''
              eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
            ''
        }

      '';

      oh-my-zsh = {
        enable = true;
        plugins = [
          "aliases"
          "git"
          "fzf"
          "docker"
          "docker-compose"
          "kubectl"
          "tmux"
        ];
      };
    };
  };
  # Skip the home-configuration.nix reference manpage; it rebuilds on every
  # home-manager bump. html and json manuals are already off by default.
  manual.manpages.enable = false;

  home = {
    stateVersion = "26.05";
    inherit homeDirectory;

    packages =
      with pkgs;
      [
        # Terminal
        alacritty
        wezterm

        # Tmux
        tmux
        tmuxPlugins.vim-tmux-navigator
        tmuxPlugins.sensible
        tmuxPlugins.tmux-fzf
        tmuxPlugins.fzf-tmux-url
        tmuxifier

        # Terminal Utils
        bash
        bat
        bat-extras.batman
        bottom # btm, alternative to top
        delta
        zoxide
        lsd
        fzf
        jq
        ripgrep
        neo-cowsay
        tree
        gnused
        gnupg
        tldr
        fd # find
        yazi # file manager
        hyperfine # benchmarking tool
        # sesh # tmux session manager - nix is quite out of date
        herdr

        devenv

        # Zsh
        oh-my-zsh

        # Editors
        neovim

        tree-sitter

        # Tools
        nixfmt
        statix
        qmk
        turso-cli
        sops
        age
        ssh-to-age

        # Databases
        postgresql

        # Git
        git
        lazygit
        git-absorb
        git-extras
        diffsitter
        difftastic
        mergiraf
        gh # GitHub CLI
        glab # Gitlab CLI
        git-ps-rs # https://git-ps.sh/
        # TODO: add this back git-spice

        # Containers
        docker
        docker-buildx
        docker-compose
        lazydocker
        kubernetes-helm
        k9s
        kubectl

        azure-cli
        # terraform

        # Rice
        starship

        # Frontend
        nodejs_22
        bun
        pnpm
        yarn

        # Languages
        go
        libllvm
        luajitPackages.luacheck
        rustup
        cargo-binstall
        nil

        netcoredbg

      ]
      ++ lib.optionals isDarwin [
        obsidian

        colima

        # Utils
        karabiner-elements
        hidden-bar

        aerospace
        jankyborders
        sketchybar
      ];

    activation = {
      installtmp = lib.hm.dag.entryAfter [ "installtmp" ] ''
        # At this point, PATH should be set up
        PATH="${homeDirectory}/.nix-profile/bin:$PATH"

        # Install or update tmux package manager (TPM)
        dir='$HOME/.tmux/plugins/tpm'
        repo='https://github.com/tmux-plugins/tpm'

        if [ -d "$dir/.git" ]; then
          ${pkgs.git}/bin/git -C "$dir" pull --ff-only
        else
          ${pkgs.git}/bin/git clone "$repo" "$dir"
        fi

        # Fix for npm global packages
        if [ ! -d '$HOME/.cache/npm/global' ]; then
          ${pkgs.nodejs_22}/bin/npm config set prefix "$HOME/.cache/npm/global"
          mkdir -p "$HOME/.cache/npm/global" 
        fi


        # Install yazi packages
        # ${pkgs.yazi}/bin/ya pkg install
      '';
    };
  };

  imports = [
    sops-nix.homeManagerModules.sops
    ./home-secrets.nix
  ];
}
