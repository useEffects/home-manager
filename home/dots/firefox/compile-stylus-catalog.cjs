const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const [workerDir, catalogDir, outputDir, lightFlavor, darkFlavor, accentColor] =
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
  const styles = [];
  for (const dir of dirs) {
    try {
      const sourceCode = inlineLibraries(fs.readFileSync(
        path.join(catalogDir, "styles", dir, "catppuccin.user.less"),
        "utf8",
      ));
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
