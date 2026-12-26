const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const [workerDir, catalogDir, outputDir, lightFlavor, darkFlavor, accentColor, leetcodeDir, gmailPatch] =
  process.argv.slice(2);
const compiler = vm.createContext({
  console,
  URL,
  location: new URL("https://offline.invalid/js/worker.js"),
  navigator: {},
  performance,
  setTimeout(callback, delay, ...args) {
    return setTimeout(callback, delay, ...args).unref();
  },
  clearTimeout,
  close() {},
  importScripts(file) {
    if (path.basename(file) !== file) throw new Error(`Unexpected worker import: ${file}`);
    vm.runInContext(fs.readFileSync(path.join(workerDir, file), "utf8"), compiler, { filename: file });
  },
});
compiler.self = compiler;
compiler.importScripts("worker.js");

function runWorker(command, ...args) {
  return new Promise((resolve, reject) => {
    compiler.onmessage({
      data: { id: 1, args: [command, ...args] },
      ports: [{ postMessage: ({ res, err }) => (err ? reject(err[0]) : resolve(res)) }],
    });
  });
}

function inlineLibraries(source, imported = new Set()) {
  return source.replace(
    /@import\s+"https:\/\/userstyles\.catppuccin\.com\/lib\/([\w/-]+\.less)";/g,
    (_, file) => {
      if (imported.has(file)) return "";
      imported.add(file);
      return inlineLibraries(fs.readFileSync(path.join(catalogDir, "lib", file), "utf8"), imported);
    },
  );
}

function replaceRequired(source, search, replacement) {
  const edited = source.replace(search, replacement);
  if (source === edited) throw new Error(`Compatibility rule no longer matches: ${search}`);
  return edited;
}

const browserFlavors = `  :root {
    @media (prefers-color-scheme: light) {
      #catppuccin(@lightFlavor);
    }
    @media (prefers-color-scheme: dark) {
      #catppuccin(@darkFlavor);
    }
  }`;

const compatibility = {
  github: (source) => replaceRequired(
    source, /\[(data-(?:dark|light)-theme)="(dark|light)"\]/g, '[$1^="$2"]',
  ),
  gmail: (source) => replaceRequired(
    source, "    /* Gmail logo */", `${fs.readFileSync(gmailPatch, "utf8")}\n    /* Gmail logo */`,
  ),
  youtube(source) {
    source = replaceRequired(source, 'domain("youtube.com")',
      'url-prefix("https://www.youtube.com/"), url-prefix("https://youtube.com/")');
    source = replaceRequired(source, 'url-prefix("https://studio.youtube.com")',
      'url-prefix("https://studio.youtube.com/")');
    source = replaceRequired(source, `  :root[dark] {
    #catppuccin(@darkFlavor);
  }
  :root:not([dark]) {
    #catppuccin(@lightFlavor);
  }`, browserFlavors);
    source = replaceRequired(source, `  :root[dark] {
    #catppuccin(@darkFlavor);
  }
  :root {
    #catppuccin(@lightFlavor);
  }`, browserFlavors);
    source = replaceRequired(source, `  html[darker-dark-theme] {
    #catppuccin(@darkFlavor);
  }
  html {
    #catppuccin(@lightFlavor);
  }`, browserFlavors);
    return replaceRequired(source, "      [darker-dark-theme],", "      [darker-dark-theme],\n      ytd-app,");
  },
  leetcode(source) {
    const colors = {
      "blue-accent": "lavender",
      cyan: "mauve",
      blue: "blue",
      "blue-dark": "sapphire",
      orange: "peach",
      "orange-dark": "yellow",
      red: "maroon",
      "red-dark": "red",
      green: "green",
      "green-dark": "teal",
      purple: "mauve",
    };
    for (const [property, role] of Object.entries(colors)) {
      source = replaceRequired(source, new RegExp(`--${property}: #[\\da-f]{6};`, "i"), `--${property}: @${role};`);
    }
    source = replaceRequired(source,
      /^[ \t]*@import url\("https:\/\/fonts\.googleapis\.com\/[^"]+"\);\r?\n/m, "");
    source = replaceRequired(source, /^[ \t]*font-family: "JetBrains Mono"(?:,\s*sans-serif)?;\r?\n/gm, "");
    source = replaceRequired(source, "--text-sd-success: var(--red);", "--text-sd-success: var(--green);");
    source = replaceRequired(source, "    .mtk1 {", `    .monaco-editor,
    .monaco-editor .monaco-editor-background,
    .monaco-editor .margin {
        background-color: var(--bg-code) !important;
    }

    .mtk1 {`);
    return `${source}\n/*! ${fs.readFileSync(path.join(leetcodeDir, "LICENSE"), "utf8")} */\n`;
  },
};

const scopeKeys = ["domains", "regexps", "urlPrefixes", "urls"];

function scopeSections(sections, name) {
  const targets = {};
  for (const section of sections) {
    for (const key of scopeKeys) {
      if (section[key]?.length) {
        targets[key] = [...new Set([...(targets[key] || []), ...section[key]])];
      }
    }
  }
  if (!Object.keys(targets).length) throw new Error(`${name} has no site scopes`);

  // Keep shared imports and rules local to this style's sites.
  return sections.map((section) =>
    scopeKeys.some((key) => section[key]?.length) ? section : { ...section, ...targets },
  );
}

async function main() {
  const dirs = fs.readdirSync(path.join(catalogDir, "styles"), { withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) => entry.name)
    .sort();
  const sources = dirs.map((dir) => [dir, path.join(catalogDir, "styles", dir, "catppuccin.user.less")]);
  sources.push(["leetcode", path.join(leetcodeDir, "catppuccin.user.less")]);
  const styles = [];
  for (const [dir, file] of sources) {
    try {
      let sourceCode = fs.readFileSync(file, "utf8");
      const adjust = compatibility[dir];
      if (adjust) {
        // Stylus recompiles the source on import; keep local fixes out of upstream auto-updates.
        sourceCode = adjust(sourceCode).replace(/^@updateURL[ \t]+[^\n]+\n/m, "");
      }
      sourceCode = inlineLibraries(sourceCode);
      const { metadata } = await runWorker("metaParse", sourceCode);
      const vars = metadata.vars;
      for (const [option, value] of Object.entries({ lightFlavor, darkFlavor, accentColor })) {
        if (!vars[option]?.options?.some((choice) => choice.name === value)) {
          throw new Error(`Unsupported ${option}: ${value}`);
        }
        vars[option].default = value;
      }
      const [sections] = await runWorker(
        "compileUsercss", sourceCode, metadata.preprocessor, structuredClone(vars),
      );
      styles.push({
        name: metadata.name,
        enabled: true,
        author: metadata.author,
        description: metadata.description,
        url: metadata.homepageURL,
        ...(adjust ? { updateUrl: null } : {}),
        sections: scopeSections(sections, metadata.name),
        sourceCode,
        usercssData: metadata,
      });
    } catch (error) {
      throw new Error(`${dir}: ${error.message || error}`, { cause: error });
    }
  }
  if (!styles.length) throw new Error("The Catppuccin catalog was empty");

  const storage = { dbInChromeStorage: true };
  for (const [index, style] of styles.entries()) {
    const id = index + 1;
    storage[`style-${id}`] = { ...style, id };
  }
  fs.mkdirSync(outputDir);
  fs.writeFileSync(path.join(outputDir, "storage.json"), JSON.stringify(storage));
  fs.writeFileSync(path.join(outputDir, "import.json"), JSON.stringify(styles));
  console.log(`Compiled ${styles.length} Catppuccin styles`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
