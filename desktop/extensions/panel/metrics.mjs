export function cpuTicks(stat) {
    const line = stat.split('\n', 1)[0];
    if (!line.startsWith('cpu '))
        throw new Error('Missing aggregate CPU counter');
    const ticks = line.trim().split(/\s+/).slice(1, 9).map(Number);
    if (ticks.length !== 8 || !ticks.every(Number.isFinite))
        throw new Error('Invalid CPU counters');
    return {total: ticks.reduce((sum, tick) => sum + tick, 0), idle: ticks[3] + ticks[4]};
}

export function cpuUsage(previous, current) {
    if (!previous || current.total <= previous.total || current.idle < previous.idle)
        return null;
    const total = current.total - previous.total;
    const idle = current.idle - previous.idle;
    return idle <= total ? Math.round((total - idle) / total * 100) : null;
}

export function memoryUsage(meminfo) {
    const read = key => Number(meminfo.match(new RegExp(`^${key}:\\s*(\\d+)\\s+kB$`, 'm'))?.[1]);
    const total = read('MemTotal');
    const available = read('MemAvailable');
    if (!(total > 0) || !(available >= 0 && available <= total))
        throw new Error('Invalid memory counters');
    return Math.round((total - available) / total * 100);
}

export function diskUsage(used, available) {
    if (!Number.isFinite(used) || !Number.isFinite(available) || used < 0 || available < 0 || used + available <= 0)
        throw new Error('Invalid disk counters');
    // Match df: blocks reserved from non-root users are neither used nor available.
    return Math.ceil(100 * used / (used + available));
}
