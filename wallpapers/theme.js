if (new URLSearchParams(location.search).get("flavor") === "latte") {
  document.documentElement.dataset.flavor = "latte";
}

async function renderWallpaper(width, height) {
  if (!Number.isInteger(width) || !Number.isInteger(height) ||
      width < 1 || height < 1 || width > 32767 || height > 32767 ||
      width * height > 67108864) {
    throw new RangeError("Choose valid wallpaper dimensions within browser canvas limits.");
  }

  const source = document.querySelector("svg.wallpaper");
  if (!source) {
    throw new Error("This page does not contain an SVG wallpaper.");
  }

  const clone = source.cloneNode(true);
  clone.setAttribute("width", width);
  clone.setAttribute("height", height);

  const rootStyle = getComputedStyle(document.documentElement);
  const palette = Array.from(rootStyle)
    .filter((name) => name.startsWith("--"))
    .map((name) => `${name}:${rootStyle.getPropertyValue(name).trim()};`)
    .join("");
  const style = document.createElementNS("http://www.w3.org/2000/svg", "style");
  style.textContent = `:root{${palette}}`;
  clone.prepend(style);

  const svg = new Blob(
    [new XMLSerializer().serializeToString(clone)],
    { type: "image/svg+xml;charset=utf-8" }
  );
  const url = URL.createObjectURL(svg);
  try {
    const image = new Image();
    image.src = url;
    await image.decode();

    const canvas = document.createElement("canvas");
    canvas.width = width;
    canvas.height = height;
    const context = canvas.getContext("2d");
    if (!context) {
      throw new Error("The browser could not create a wallpaper rendering canvas.");
    }
    context.drawImage(image, 0, 0, width, height);

    return await new Promise((resolve, reject) => {
      canvas.toBlob((blob) => {
        if (blob) resolve(blob);
        else reject(new Error("The browser could not encode the wallpaper as PNG."));
      }, "image/png");
    });
  } finally {
    URL.revokeObjectURL(url);
  }
}

async function downloadWallpaper(width, height, filename = "wallpaper.png") {
  const png = await renderWallpaper(width, height);
  const url = URL.createObjectURL(png);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
