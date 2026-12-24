export function getRate(previous, current) {
    if (!previous ||
        previous.iface !== current.iface ||
        current.bytes < previous.bytes ||
        current.time <= previous.time)
        return null;

    return Number(current.bytes - previous.bytes) * 1e6 / (current.time - previous.time);
}

export function formatRate(rate) {
    if (rate === null)
        return '\u2014';

    const units = ['B/s', 'kB/s', 'MB/s', 'GB/s'];
    let scale = 0;
    while (rate >= 1000 && scale < units.length - 1) {
        rate /= 1000;
        scale++;
    }

    return `${rate.toFixed(scale === 0 ? 0 : 1)} ${units[scale]}`;
}
