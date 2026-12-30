function forIcon(name) {
    return Object.prototype.hasOwnProperty.call(byId, name) ? byId[name] : "";
}

function forLauncher(url) {
    const id = String(url).match(/(?:^applications:|\/)([^/?#]+)\.desktop$/)?.[1];
    return forIcon(id);
}
