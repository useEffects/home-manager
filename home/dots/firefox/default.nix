{
  config,
  lib,
  pkgs,
  ...
}:

let
  policies = import ../../../appearance/firefox-policies.nix { inherit pkgs; };
  githubUserstyle = pkgs.fetchurl {
    name = "catppuccin-github.user.css";
    url = "https://raw.githubusercontent.com/catppuccin/userstyles/e60d1fc2afd0f8e28598f06f6df9c8458fbbfbe5/styles/github/catppuccin.user.less";
    hash = "sha256-jqPDityRV45MlKuklHCIHpAoclec9vygw1Ibmt6xu8I=";
  };
  userstyleLibrary = pkgs.fetchurl {
    url = "https://userstyles.catppuccin.com/lib/std/v1.less";
    hash = "sha256-XK9Oqan7Kz81DNyE3+ryl5sPi/OpvV+EkgL7WuLoGfM=";
  };
  githubStyle =
    pkgs.runCommandLocal "catppuccin-github.user.css" { nativeBuildInputs = [ pkgs.lessc ]; }
      ''
        {
          printf '@lightFlavor: %s;\n@darkFlavor: %s;\n@accentColor: %s;\n' \
            ${lib.escapeShellArg windowControls.variants.light} \
            ${lib.escapeShellArg windowControls.variants.dark} \
            ${lib.escapeShellArg config.catppuccin.accent}
          sed '1,/^==\/UserStyle== \*\/$/d' ${githubUserstyle}
        } > github.less
        substituteInPlace github.less \
          --replace-fail '@import "https://userstyles.catppuccin.com/lib/std/v1.less";' "$(cat ${userstyleLibrary})"

        {
          sed -n '1,/^==\/UserStyle== \*\/$/ { /^@\(preprocessor\|var\|updateURL\) /!p; }' ${githubUserstyle}
          lessc --no-color github.less
        } > "$out"
      '';
  installGithubStyle = pkgs.writeScriptBin "install-catppuccin-github-style" ''
    #!${lib.getExe pkgs.python3}
    from http.server import BaseHTTPRequestHandler, HTTPServer
    from pathlib import Path
    import subprocess
    import time

    style = Path("${githubStyle}").read_bytes()
    path = "/github.user.css"

    class StyleHandler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path != path:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(style)))
            self.end_headers()
            self.wfile.write(style)
            self.server.downloads += 1

    # Stylus may ignore file: launch URLs. Serve only this style, locally, long
    # enough for Firefox's navigation and Stylus's own download.
    with HTTPServer(("127.0.0.1", 0), StyleHandler) as server:
        server.timeout = 1
        server.downloads = 0
        url = f"http://127.0.0.1:{server.server_port}{path}"
        browser = subprocess.Popen(["${lib.getExe config.programs.firefox.finalPackage}", "--new-window", url])
        deadline = time.monotonic() + 30
        while server.downloads < 2 and time.monotonic() < deadline:
            if browser.poll() not in (None, 0):
                raise SystemExit(f"Could not open Firefox (exit {browser.returncode}).")
            server.handle_request()
        if server.downloads < 2:
            raise SystemExit("Stylus did not request the style. Make sure Stylus is enabled in Firefox.")
        print("Confirm Install Style in the Firefox tab.")
  '';
  windowControls = import ../../../appearance/window-controls.nix;
  windowStyle = windowControls.forVariant (
    lib.importJSON "${config.catppuccin.sources.palette}/palette.json"
  );
  titlebarClasses = {
    close = ".titlebar-close";
    minimize = ".titlebar-min";
    maximize = ":is(.titlebar-max, .titlebar-restore)";
  };
  titlebarButtons =
    scheme: variant:
    let
      style = windowStyle variant;
    in
    ''
      @media (prefers-color-scheme: ${scheme}) and (forced-colors: none) {
        .titlebar-buttonbox {
          --titlebar-button-size: ${toString windowControls.geometry.pitch}px !important;
          --titlebar-button-spacing: 0px !important;
          --titlebar-button-end-spacing: 0px !important;
          margin-inline-end: ${toString (windowControls.geometry.gap / 2)}px;
        }

        .titlebar-button > .toolbarbutton-icon {
          background-image: none !important;
          clip-path: circle(${toString (windowControls.geometry.diameter / 2)}px);
        }

        .titlebar-button:hover > .toolbarbutton-icon { opacity: ${
          toString (1.0 - windowControls.shade.hover)
        }; }
        .titlebar-button:active > .toolbarbutton-icon { opacity: ${
          toString (1.0 - windowControls.shade.pressed)
        }; }

        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (control: background: ''
            .titlebar-button${titlebarClasses.${control}} > .toolbarbutton-icon {
              background-color: ${background} !important;
            }
          '') style.buttons
        )}
      }
    '';
in
{
  home.packages = [ installGithubStyle ];

  catppuccin.firefox = {
    enable = true;
    force = true;
  };
  programs.firefox = {
    enable = true;
    configPath = lib.mkDefault ".mozilla/firefox";
    profiles.default = {
      settings."toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      userChrome = lib.concatStrings (lib.mapAttrsToList titlebarButtons windowControls.variants);
    };
    inherit policies;
    package = pkgs.firefox.overrideAttrs (old: {
      # Firefox compares this literally to the executable in the default desktop entry.
      makeWrapperArgs = old.makeWrapperArgs ++ [
        "--set"
        "MOZ_APP_LAUNCHER"
        "${placeholder "out"}/bin/firefox"
      ];

      # System policies take precedence over packaged policies. Ship the signed
      # bundles in Firefox's distribution directory for Home Manager users too.
      buildCommand =
        old.buildCommand
        + lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            id: addon:
            "ln -s ${lib.escapeShellArg (lib.removePrefix "file://" addon.install_url)} \"$libDir/distribution/extensions/\"${lib.escapeShellArg "${id}.xpi"}"
          ) policies.ExtensionSettings
        )
        + "\n";
    });
  };

  xdg = {
    dataFile."catppuccin/userstyles/github.user.css".source = githubStyle;
    mimeApps = {
      enable = true;
      defaultApplications = lib.genAttrs [
        "text/html"
        "application/xhtml+xml"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ] (_: "firefox.desktop");
    };
  };
}
