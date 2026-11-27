{
  config,
  lib,
  pkgs,
  pkgs-latest,
  nixpkgs,
  nixpkgs-latest,
  nix,
  ...
}:
{
  # This value determines the Home Manager release that your configuration is
  # compatible with. This helps avoid breakage when a new Home Manager release
  # introduces backwards incompatible changes.
  #
  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager
  # release notes.
  home.stateVersion = "25.11"; # Please read the comment before changing.

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs; [
    # # It is sometimes useful to fine-tune packages, for example, by applying
    # # overrides. You can do that directly here, just don't forget the
    # # parentheses. Maybe you want to install Nerd Fonts with a limited number of
    # # fonts?
    # (pkgs.nerdfonts.override { fonts = [ "FantasqueSansMono" ]; })

    # # You can also create simple shell scripts directly inside your
    # # configuration. For example, this adds a command 'my-hello' to your
    # # environment:
    # (pkgs.writeShellScriptBin "my-hello" ''
    #   echo "Hello, ${config.home.username}!"
    # '')
    bat
    fd
    fzf
    htop
    httpie
    jq
    lazygit
    ncdu
    niv
    nix-du
    nil
    nixpkgs-fmt
    nurl
    ripgrep
    tmux
    xclip
    zellij
    nixfmt
    nix
    zip
    unzip
    pkgs-latest.worktrunk
  ];

  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    # # Building this configuration will create a copy of 'dotfiles/screenrc' in
    # # the Nix store. Activating the configuration will then make '~/.screenrc' a
    # # symlink to the Nix store copy.
    # ".screenrc".source = dotfiles/screenrc;
    ".tmux.conf".source = home-files/.tmux.conf;
    ".tmux/plugins/tpm".source = pkgs.fetchFromGitHub {
      owner = "tmux-plugins";
      repo = "tpm";
      rev = "99469c4a9b1ccf77fade25842dc7bafbc8ce9946";
      sha256 = "sha256-hW8mfwB8F9ZkTQ72WQp/1fy8KL1IIYMZBtZYIwZdMQc=";
    };
    # Only link starter config
    ".config/nvim/" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home-manager/nvim-kickstart";
      recursive = true;
    };
    # Only link starter config
    ".gemini/settings.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home-manager/gemini/settings.json";
    # ".config/alacritty/alacritty.yml".source = ./home-files/alacritty.yml;
    ".config/alacritty/alacritty.toml".source = ./home-files/alacritty.toml;
    ".config/zellij/config.kdl".source = ./home-files/zellij.kdl;

    # # You can also set the file content immediately.
    # ".gradle/gradle.properties".text = ''
    #   org.gradle.console=verbose
    #   org.gradle.daemon.idletimeout=3600000
    # '';
  };

  # Home Manager can also manage your environment variables through
  # 'home.sessionVariables'. If y;ou don't want to manage your shell through Home
  # Manager then you have to manually source 'hm-session-vars.sh' located at
  # either
  #
  #  ~/.nix-profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  /etc/profiles/per-user/arman/etc/profile.d/hm-session-vars.sh
  #
  home.sessionVariables = {
    EDITOR = "nvim";
    KEYTIMEOUT = 1;
    GPG_TTY = "$TTY";
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    enableNushellIntegration = true;
    nix-direnv.enable = true;
    nix-direnv.package = pkgs.nix-direnv.override { inherit nix; };
  };
  programs.git = {
    enable = true;
    ignores = [
      ".direnv"
      ".vscode"
      ".venv"
      "*.private.*"
      "ay.local.*"
    ];

    settings = {
      alias = {
        tags = "tag --sort=-creatordate";
        aliases = "config --get-regexp alias";
        co = "checkout";
        coi = "!git branch | grep \"$1\" -m 1 | xargs git checkout";
        br = "branch";
        ci = "commit";
        gl = "log --graph --pretty=format:\"%C(dim red)%h%Creset - %C(bold yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset\" --abbrev-commit";
        gls = "log --pretty=oneline --abbrev-commit";
        gfp = "push --force-with-lease";
        fe = "!git fetch origin $1:$1";
        fem = "fetch origin master:master";
        gs = "status -s -b";
      };
      user.name = "arijoon";
      core = {
        fscache = true;
        # Win machines are case insensitive
        # having the same filename with two different
        # names can cause issues
        ignorecase = true;
        eol = "lf";
      };
      rerere.enabled = true;
      branch.sort = "-committerdate";
    };
  };

  # Shell
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    history = {
      extended = true;
      ignoreAllDups = true;
      save = 100000;
      size = 100000;
    };

    localVariables = {
      COMPLETION_WAITING_DOTS = "true";
      DISABLE_UNTRACKED_FILES_DIRTY = "true";
      # FZF command setup
      # export FZF_CTRL_T_COMMAND="fd --type f --hidden";
      FZF_CTRL_T_OPTS = "--preview 'bat --color=always --line-range :50 {}'";
      FZF_ALT_C_OPTS = "--preview 'tree -c {} | head -50'";
    };

    initContent = lib.mkMerge [
      (lib.mkOrder 550 ''
        # Access systemwide zsh completions
        fpath+=(/usr/share/zsh/vendor-completions)

        # For some reason home-manager does not
        # load its own env
        # . ~/.nix-profile/etc/profile.d/nix.sh

        # Load FZF setup
        fzf-share &> /dev/null && {
          source $(fzf-share)/completion.zsh
          source $(fzf-share)/key-bindings.zsh
          source ${./zsh/fzf-completions.zsh}
        }
      '')

      # Runs after oh-my-zsh (800), before plugins (900). fzf-tab records the
      # current ^I widget as the completer it wraps; if that is fzf-completion,
      # the fzf_default_completion=fzf-tab-complete below makes them call each
      # other forever (FUNCNEST). Hand fzf-tab the plain completer instead.
      (lib.mkOrder 850 ''
        bindkey '^I' expand-or-complete
      '')

      (lib.mkOrder 1000 ''
        export GPG_TTY="$TTY"
        source ${./zsh/p10k.zsh}
        bindkey -v
        bindkey -M vicmd v edit-command-line
        # Fzf plugin takes over history search
        # bindkey '^R' history-beginning-search-backward
        bindkey '^W' history-beginning-search-forward
        bindkey "^[[H" beginning-of-line
        bindkey "^[[F" end-of-line

        # fzf-tab grabs ^I, which hides fzf's `**<TAB>` trigger. Give ^I back
        # to fzf-completion and let it fall through to fzf-tab otherwise
        # (fzf-tab itself wraps expand-or-complete, see the 850 block).
        fzf_default_completion=fzf-tab-complete
        bindkey '^I' fzf-completion

        # Auto completions using compdef must be done
        # after compinit
        # Load kubectl completions (move to local)
        # TODO remove this
        source ${./zsh/completions/kubectl.zsh}

        _nix_compfile=(''${^fpath}/_nix(N))
        if (( $#_nix_compfile )); then
          autoload -Uz _nix
          compdef _nix nix
        fi
        unset _nix_compfile

        # worktrunk shell integration (wt function wrapper + completions)
        export WORKTRUNK_BIN="${pkgs-latest.worktrunk}/bin/wt"
        eval "$(${pkgs-latest.worktrunk}/bin/wt config shell init zsh)"
      '')
    ];

    #  Added to .zshrnv
    envExtra = ''
      skip_global_compinit=1
    '';

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "zsh-completion-sync";
        # Reloads zsh completions when $FPATH / $XDG_DATA_DIRS change
        src = pkgs.fetchFromGitHub {
          owner = "BronzeDeer";
          repo = "zsh-completion-sync";
          rev = "44f4cda77e733a027dc03e9326c3f2f300e10518";
          hash = "sha256-nTxeSUlYdl25MFZoLtpYTYq661iaik1RMj21ClOMY3c=";
        };
        file = "zsh-completion-sync.plugin.zsh";
      }
      {
        name = "fzf-tab";
        src = pkgs.zsh-fzf-tab;
        file = "share/fzf-tab/fzf-tab.plugin.zsh";
      }
    ];
    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "github"
        "gitignore"
        "kubectl"
        "fzf"
      ];
    };

    shellAliases = {
      gco = "git checkout $(git branch | fzf)";
      gcor = "git checkout $(git branch --remote | fzf)";
    };

    syntaxHighlighting = {
      enable = true;
      highlighters = [
        "brackets"
      ];
      # TODO unable with next release, not yet on 23.11
      # patterns = {
      #   "rm -rf *" = "fg=white,bold,bg=red";
      # };
    };

    zsh-abbr = {
      enable = true;
      abbreviations = {
        k = "kubectl";
      };
    };
  };

  # Vim
  # For now using neovim's built in plugin manger
  # but can switch to managing all via nix
  # Example: https://github.com/azuwis/nix-config/blob/9addb1ba8aad35e50695185e3bdcc747a146f31d/common/nvchad/home.nix
  programs.neovim = {
    enable = true;
    # defaultEditor = true;
    viAlias = true;
    vimdiffAlias = true;
    withRuby = true;
    withPython3 = true;
    sideloadInitLua = true;
    # extraConfig = ":luafile ${config.home.homeDirectory}/.config/nvim/init.lua";
    extraPackages = with pkgs; [
      lua-language-server
      nil
      gcc
    ];
  };

  nix.package = nix;
  nix.extraOptions = ''
    nix-path = nixpkgs=flake:nixpkgs nixpkgs-latest=flake:nixpkgs-latest
    !include ./rhino.conf
    experimental-features = nix-command flakes
    max-jobs = 8
  '';
  nix.registry = {
    nixpkgs.flake = nixpkgs;
    nixpkgs-latest.flake = nixpkgs-latest;
  };
}
