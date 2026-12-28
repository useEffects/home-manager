{
  config,
  lib,
  pkgs,
  ...
}:

let
  bindings = import ./bindings.nix { inherit lib; };
  plugins = pkgs.vimPlugins;
  astro = pkgs.fetchFromGitHub {
    owner = "AstroNvim";
    repo = "AstroNvim";
    rev = "9ab4c7cba33688ad0f59daa28e91f5620a22a266"; # v7.1.3
    hash = "sha256-lGA3qXvwVM67wMUU/PDEx/SvKtyLqopeYOmLWv7P+Co=";
  };
  treesitter = plugins.nvim-treesitter.withPlugins (
    p: with p; [
      bash
      javascript
      json
      lua
      markdown
      markdown_inline
      python
      query
      regex
      tsx
      typescript
      vim
      vimdoc
    ]
  );
  pluginDirectory = pkgs.linkFarm "astronvim-plugins" {
    AstroNvim = astro;
    inherit (plugins)
      astrocore
      astrolsp
      astrotheme
      astroui
      ;
    LuaSnip = plugins.luasnip;
    "aerial.nvim" = plugins.aerial-nvim;
    "blink.cmp" = plugins.blink-cmp;
    "blink.compat" = plugins.blink-compat;
    catppuccin = plugins.catppuccin-nvim;
    "cmp-dap" = plugins.cmp-dap;
    "friendly-snippets" = plugins.friendly-snippets;
    "gitsigns.nvim" = plugins.gitsigns-nvim;
    "guess-indent.nvim" = plugins.guess-indent-nvim;
    "heirline.nvim" = plugins.heirline-nvim;
    "lazy.nvim" = plugins.lazy-nvim;
    "lazydev.nvim" = plugins.lazydev-nvim;
    "mini.icons" = plugins.mini-icons;
    "neo-tree.nvim" = plugins.neo-tree-nvim;
    "none-ls.nvim" = plugins.none-ls-nvim;
    "nui.nvim" = plugins.nui-nvim;
    "nvim-autopairs" = plugins.nvim-autopairs;
    "nvim-dap" = plugins.nvim-dap;
    "nvim-dap-ui" = plugins.nvim-dap-ui;
    "nvim-highlight-colors" = plugins.nvim-highlight-colors;
    "nvim-lspconfig" = plugins.nvim-lspconfig;
    "nvim-nio" = plugins.nvim-nio;
    "nvim-treesitter" = pkgs.symlinkJoin {
      name = "astronvim-treesitter";
      paths = [ treesitter ] ++ treesitter.dependencies;
    };
    "nvim-treesitter-textobjects" = plugins.nvim-treesitter-textobjects;
    "nvim-ts-autotag" = plugins.nvim-ts-autotag;
    "nvim-window-picker" = plugins.nvim-window-picker;
    "plenary.nvim" = plugins.plenary-nvim;
    "resession.nvim" = plugins.resession-nvim;
    "smart-splits.nvim" = plugins.smart-splits-nvim;
    "snacks.nvim" = plugins.snacks-nvim;
    "todo-comments.nvim" = plugins.todo-comments-nvim;
    "toggleterm.nvim" = plugins.toggleterm-nvim;
    "which-key.nvim" = plugins.which-key-nvim;
  };
in
{
  programs.neovim = {
    enable = true;
    withPython3 = true;
    withRuby = false;
    extraPackages = with pkgs; [
      bash-language-server
      fd
      lazygit
      nodejs
      pyright
      python3
      ripgrep
      ruff
      shellcheck
      shfmt
      typescript-language-server
    ];
    initLua = ''
      local profile = ${
        lib.generators.toLua { } {
          leader = bindings.leader;
          vimrc = toString (pkgs.writeText "shared-vimrc" bindings.vimrc);
          palette = "catppuccin-${config.catppuccin.flavor}";
          plugins = toString pluginDirectory;
        }
      }
    ''
    + builtins.readFile ./astronvim.lua;
  };
}
