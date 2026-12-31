const fs = require("node:fs");
const path = require("node:path");

const [root, ...themePaths] = process.argv.slice(2);
const themes = themePaths.map(file => JSON.parse(fs.readFileSync(file, "utf8")));

function replaceOnce(text, pattern, replacement) {
  const matches = text.matchAll(new RegExp(pattern, "g"));
  const match = matches.next();
  if (match.done || !matches.next().done)
    throw new Error(`ONLYOFFICE interface anchor changed: ${pattern}`);
  return text.replace(pattern, replacement);
}

function edit(file, transform) {
  const fullPath = path.join(root, file);
  fs.writeFileSync(fullPath, transform(fs.readFileSync(fullPath, "utf8")));
}

function checkColors(css, file) {
  const literals = /#[\da-f]{3,8}\b|\brgba?\(|^(?:gray|silver|black|white|transparent)$/i;
  const missing = new Set();
  for (const [, declarations] of css.matchAll(/:root[^{}]*\{([^{}]*)\}/g)) {
    for (const [, name, value] of declarations.matchAll(/(?:^|;)\s*--([\w-]+):\s*([^;}]+)/g)) {
      // Paper and existing document colors are not interface theme roles.
      if (name === "canvas-content-background" || value.includes("url(") || !literals.test(value.trim()))
        continue;
      if (!themes.every(theme => Object.hasOwn(theme.colors, name)))
        missing.add(name);
    }
  }
  if (missing.size)
    throw new Error(`Unmapped ONLYOFFICE colors in ${file}: ${[...missing].join(", ")}`);
}

const themeDir = path.join(root, "uithemes");
fs.mkdirSync(themeDir, { recursive: true });
for (const theme of themes)
  fs.writeFileSync(path.join(themeDir, `${theme.id}.json`), JSON.stringify(theme));

// Use the native theme ID before the landing page or the editor bundle paints.
const earlyTheme = `<script>
  document.documentElement.dataset.onlyofficeTheme = window.RendererProcessVariable?.theme?.id ?? "";
</script>`;
const paletteCSS = themes.map(({ id, type, colors }) => {
  const selector = `:root[data-onlyoffice-theme="${id}"]`;
  const tokens = Object.entries(colors).map(([name, value]) => `--${name}: ${value};`).join("\n");
  return `${selector}, ${selector} body {
    ${tokens}
    color-scheme: ${type};
    scrollbar-color: var(--background-scroll-thumb) var(--canvas-background);
  }`;
}).join("\n");

const themedHTML = (html, css) => replaceOnce(html, "</head>", `${earlyTheme}\n<style>${paletteCSS}\n${css}</style>\n</head>`);

edit("index.html", html => {
  checkColors(html, "index.html");
  html = replaceOnce(html, /O\(y,\(\)=>D\("settUITheme"\)\),.+?(?=O\(C,\(\)=>D\("settOptLaunchMode"\)\))/, "v.remove(),");
  html = replaceOnce(html, /<style rel="stylesheet" crossorigin>[\s\S]*?<\/style>/, bundledCSS =>
    bundledCSS
      .replaceAll(/box-shadow:[^;}]*#[\da-f]{3,8}[^;}]*/gi, "box-shadow:none")
      .replaceAll(/background-color:#000000(?:4d|80)/gi, "background-color:var(--background-scrim)")
  );

  for (const [format, editor] of [["docx", "document"], ["xlsx", "spreadsheet"], ["pptx", "presentation"], ["pdf", "pdf"]]) {
    html = replaceOnce(html, new RegExp(`<symbol id="${format}-big"[^>]*>[\\s\\S]*?</symbol>`), figure =>
      figure.replaceAll(/fill="#[\da-f]+"/gi, fill =>
        fill.toLowerCase() === 'fill="#fff"' ? 'fill="var(--background-normal)"' : `fill="var(--tile-${editor})"`
      )
    );
  }

  return themedHTML(html, `
    :root[data-onlyoffice-theme] body { background: var(--background-tabbar); }
    .doc-type-item .format-label { background: var(--background-normal); }
    .doc-type-item .format-label span { color: var(--text-normal); }
    .doc-type-item .icon { filter: none; }
    .about-beta-badge { background: var(--background-normal-element); color: var(--tile-beta); }
    .update-icon[data-icon=success] { fill: var(--icon-success); }
    .update-icon[data-icon=error] { fill: var(--icon-red); }
    .update-icon[data-icon=load], .update-icon[data-icon=lastcheck] { fill: var(--update-progress); }
    .roller div:after { background: var(--text-secondary); }
  `);
});

for (const [editor, mode, cssFile] of [
  ...["document", "spreadsheet", "presentation", "pdf", "visio"].map(editor => [editor, "main", "app.css"]),
  ["document", "forms", "app-all.css"],
]) {
  const folder = `editors/web-apps/apps/${editor}editor/${mode}`;
  const css = `${folder}/resources/css/${cssFile}`;
  checkColors(fs.readFileSync(path.join(root, css), "utf8"), css);
  if (mode === "main" &&
      (!fs.readFileSync(path.join(root, folder, "app/view/ViewTab.js"), "utf8").includes('id="slot-btn-interface-theme"') ||
       !fs.readFileSync(path.join(root, folder, "app/view/FileMenuPanels.js"), "utf8").includes("tr.themes")))
    throw new Error(`ONLYOFFICE theme picker markup changed in ${folder}`);

  edit(`${folder}/index.html`, html => {
    // Keep baked-in glyph shapes while using the palette for their ink.
    html = replaceOnce(html, /<body (?:role="application"|class="embed-body")>/, `$&
    <svg width="0" height="0" aria-hidden="true" style="position:absolute">
      <filter id="onlyoffice-catppuccin-ink" color-interpolation-filters="sRGB">
        <feFlood style="flood-color:var(--icon-normal)" />
        <feComposite in2="SourceAlpha" operator="in" />
      </filter>
    </svg>`);

    return themedHTML(html, `
    /* Do not hide the dark-document toggle or document formatting controls. */
    #slot-btn-interface-theme, .group:has(> #slot-btn-interface-theme:only-child),
    .separator-theme, tr.themes, tr.themes + tr.divider { display: none !important; }
    :root[data-onlyoffice-theme] .dropdown-menu { box-shadow: none; }
    /* Target button glyphs, not document color chips or presentation previews. */
    :root[data-onlyoffice-theme] .btn-header .icon:not(.icon-custom),
    :root[data-onlyoffice-theme] button:is(.btn-toolbar, .btn-category) i.toolbar__icon:not(.icon-custom, [class*=" animation-"]) {
      filter: url(#onlyoffice-catppuccin-ink);
    }
    :root[data-onlyoffice-theme] .synch-tip-root .tip-header span,
    :root[data-onlyoffice-theme] #file-menu-panel .new-hint {
      background: var(--background-accent-button);
      color: var(--text-inverse);
    }
    :root[data-onlyoffice-theme] .loadmask {
      --sk-shadow-toolbar: none;
      --sk-background-toolbar: var(--background-toolbar);
      --sk-background-toolbar-controls: var(--background-toolbar);
      --sk-background-toolbar-header-word: var(--toolbar-header-document);
      --sk-background-toolbar-header-cell: var(--toolbar-header-spreadsheet);
      --sk-background-toolbar-header-slide: var(--toolbar-header-presentation);
      --sk-background-toolbar-header-pdf: var(--toolbar-header-pdf);
      --sk-background-toolbar-header-visio: var(--toolbar-header-visio);
      --sk-background-toolbar-tab: var(--background-toolbar-tab);
      --sk-background-toolbar-button: var(--highlight-button-hover);
      --sk-canvas-background: var(--canvas-background);
      --sk-canvas-page-border: var(--canvas-page-border);
      --skeleton-canvas-page-border: var(--canvas-page-border);
    }
  `);
  });
}

const forms = "editors/web-apps/apps/documenteditor/forms/app";
edit(`${forms}/view/ApplicationView.js`, js => replaceOnce(
  js,
  /\{caption: this\.txtTheme, value: 'theme',[\s\S]+?(?=\{caption: this\.textZoom, value: 'zoomn')/,
  "{caption: this.txtDarkMode, value: 'dark-mode', iconCls: 'mi-icon', checkable: true},\n                        "
));
edit(`${forms}/controller/ApplicationController.js`, js => {
  js = replaceOnce(js, /            var current = Common\.UI\.Themes\.currentThemeId\(\);\s+_\.each\(this\.view\.mnuThemes\.items,[\s\S]+?\}\);\r?\n/, "");
  return replaceOnce(
    js,
    /            if \(Common\.UI\.Themes\.available\(\)\) \{\s+const _fill_themes[\s\S]+?(?=            if \( !this\.embedConfig\.shareUrl)/,
    `            this.view.menuItemsDarkMode = menuItems[12];
            this.view.menuItemsDarkMode.setDisabled(!Common.UI.Themes.isDarkTheme());
            this.view.menuItemsDarkMode.setChecked(Common.UI.Themes.isContentThemeDark());
            this.view.menuItemsDarkMode.on('click', _.bind(this.onDarkModeClick, this));
            Common.NotificationCenter.on('uitheme:changed', this.onThemeChange.bind(this));
            Common.NotificationCenter.on('contenttheme:dark', this.onContentThemeChangedToDark.bind(this));

`
  );
});
