{ lib }:

let
  leader = " ";
  useSystemClipboard = false;
  search = {
    hlsearch = false;
    incsearch = true;
  };
  remap = modes: before: after: {
    inherit modes before;
    vscode.after = after;
    native = lib.concatStrings after;
    neovim = null;
  };
  action = modes: before: command: native: neovim: {
    inherit
      modes
      before
      native
      neovim
      ;
    vscode.commands = [ command ];
  };
  bindings = [
    (remap [ "i" ] [ "j" "k" ] [ "<Esc>" ])
    (remap [ "n" ] [ "<leader>" "h" ] [ "<C-W>" "h" ])
    (remap [ "n" ] [ "<leader>" "l" ] [ "<C-W>" "l" ])
    (remap [ "n" ] [ "<C-h>" ] [ "<C-W>" "h" ])
    (remap [ "n" ] [ "<C-l>" ] [ "<C-W>" "l" ])
    (remap [ "n" ] [ "<C-W>" "\\" ] [ "<C-W>" "v" ])
    (remap [ "n" ] [ "<C-W>" "-" ] [ "<C-W>" "s" ])
    (remap [ "n" "x" "o" ] [ "L" ] [ "$" ])
    (remap [ "n" "x" "o" ] [ "H" ] [ "^" ])
    (remap [ "n" "x" ] [ "J" ] [ "1" "0" "j" ])
    (remap [ "n" "x" ] [ "K" ] [ "1" "0" "k" ])
    (remap [ "n" "x" ] [ "d" ] [ "\"" "_" "d" ])
    (remap [ "n" "x" ] [ "c" ] [ "\"" "_" "c" ])
    (remap [ "n" ] [ "D" ] [ "\"" "_" "D" ])
    (remap [ "n" ] [ "d" "d" ] [ "\"" "_" "d" "d" ])
    (remap [ "n" ] [ "C" ] [ "\"" "_" "C" ])
    (remap [ "n" ] [ "c" "c" ] [ "\"" "_" "c" "c" ])
    (remap [ "n" "x" ] [ "x" ] [ "d" ])
    (remap [ "n" ] [ "x" "x" ] [ "d" "d" ])

    (action [ "i" ] [ "<C-Space>" ] "editor.action.triggerSuggest" null null)
    (action [ "n" ] [ "<C-Space>" ] "editor.action.showHover" null "<Cmd>lua vim.lsp.buf.hover()<CR>")
    (action [ "n" ] [ "<leader>" "n" ] "editor.action.marker.next" "<Cmd>cnext<CR>"
      "<Cmd>lua vim.diagnostic.jump({count = 1})<CR>"
    )
    (action [ "n" ] [ "<leader>" "p" ] "editor.action.marker.prev" "<Cmd>cprevious<CR>"
      "<Cmd>lua vim.diagnostic.jump({count = -1})<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "a" ] "workbench.action.showAllSymbols" null
      "<Cmd>lua require('snacks').picker.lsp_workspace_symbols()<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "s" ] "workbench.action.gotoSymbol" null
      "<Cmd>lua require('snacks').picker.lsp_symbols()<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "r" ] "workbench.action.quickOpenRecent" "<Cmd>browse oldfiles<CR>"
      "<Cmd>lua require('snacks').picker.recent()<CR>"
    )
    (action [ "n" ] [ "<leader>" "r" "n" ] "editor.action.rename" null
      "<Cmd>lua vim.lsp.buf.rename()<CR>"
    )
    (action [ "n" ] [ "<leader>" "c" "a" ] "editor.action.quickFix" null
      "<Cmd>lua vim.lsp.buf.code_action()<CR>"
    )
    (action [ "n" ] [ "<leader>" "g" ] "workbench.view.explorer" "<Cmd>Lexplore<CR>"
      "<Cmd>Neotree toggle<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "f" ] "workbench.action.quickOpen" ":find<Space>"
      "<Cmd>lua require('snacks').picker.files()<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "t" ] "workbench.action.selectTheme" ":colorscheme<Space>"
      "<Cmd>lua require('snacks').picker.colorschemes()<CR>"
    )
    (action [ "n" ] [ "<leader>" "f" "g" ] "workbench.view.search" null
      "<Cmd>lua require('snacks').picker.grep()<CR>"
    )
    (action [ "n" ] [ "<leader>" "y" ] "editor.action.formatDocument" null
      "<Cmd>lua vim.lsp.buf.format()<CR>"
    )
    (action [ "n" ] [ "<C-j>" ] "editor.action.moveLinesDownAction" "<Cmd>move .+1<CR>" null)
    (action [ "n" ] [ "<C-k>" ] "editor.action.moveLinesUpAction" "<Cmd>move .-2<CR>" null)
    (action [ "x" ] [ "<C-j>" ] "editor.action.moveLinesDownAction" ":move '>+1<CR>gv" null)
    (action [ "x" ] [ "<C-k>" ] "editor.action.moveLinesUpAction" ":move '<-2<CR>gv" null)
  ];
  vscodeModes = {
    i = "insert";
    n = "normal";
    x = "visual";
    o = "operatorPending";
  };
  vimMap =
    mode: before: rhs:
    "${mode}noremap ${
      lib.concatMapStrings (key: if key == "\\" then "<Bslash>" else key) before
    } ${rhs}";
  nativeMappings = lib.concatMapStringsSep "\n" (
    {
      modes,
      before,
      native,
      neovim,
      ...
    }:
    lib.concatMapStringsSep "\n" (
      mode:
      if neovim == null then
        lib.optionalString (native != null) (vimMap mode before native)
      else
        ''
          if has('nvim')
            ${vimMap mode before neovim}
          ${lib.optionalString (native != null) "else\n  ${vimMap mode before native}"}
          endif
        ''
    ) modes
  ) bindings;
in
{
  inherit leader;
  vimrc = ''
    let mapleader = ${builtins.toJSON leader}
    set clipboard=${lib.optionalString useSystemClipboard "unnamedplus"}
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: value: "set ${lib.optionalString (!value) "no"}${name}") search
    )}
    ${nativeMappings}
  '';
  vscode = {
    "vim.leader" = if leader == " " then "<space>" else leader;
    "vim.useSystemClipboard" = useSystemClipboard;
  }
  // lib.mapAttrs' (name: lib.nameValuePair "vim.${name}") search
  // lib.mapAttrs' (
    mode: name:
    lib.nameValuePair "vim.${name}ModeKeyBindingsNonRecursive" (
      map ({ before, vscode, ... }: { inherit before; } // vscode) (
        builtins.filter (binding: builtins.elem mode binding.modes) bindings
      )
    )
  ) vscodeModes;
}
