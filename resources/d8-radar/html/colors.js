// d8-radar: what each GetRadarVoxels cell is, and the colours of the themes (also loaded by
// tests/d8-mapcolors_test.js with node).
(function (root) {
    // GetRadarVoxels cells: 0 air, 1 solid, 2 door, 3 water, 4 foliage or crop, 5 container or workstation
    const KIND = { 1: 'wall', 2: 'door', 3: 'water', 4: 'foliage', 5: 'container' };
    // the same cells by name, as older or other pages send them
    const NAMED = {
        w: 'wall', wall: 'wall', solid: 'wall', d: 'door', door: 'door', water: 'water',
        foliage: 'foliage', plant: 'foliage', crop: 'foliage', c: 'container', container: 'container',
    };

    // null for air; anything unknown draws as a wall
    function voxelKind(val) {
        if (!val) return null;
        if (typeof val === 'number') return KIND[val] || 'wall';
        if (typeof val === 'string') return NAMED[val.toLowerCase()] || 'wall';
        return 'wall';
    }

    const THEMES = {
        dark: {
            bg: '#0d0a08',
            grid: '#1d1713',
            ring: '#2e2620',
            below: 'rgba(118, 107, 96, 0.25)',
            wall: '#52463d',
            above: 'rgba(168, 156, 144, 0.24)',
            door: '#e3561a',
            container: '#8fcf3c',
            water: '#2b4d66',
            foliage: '#355a2c',
            sweep: 'rgba(227, 86, 26, 0.22)',
            sweepLine: '#e3561a',
            zombie: '#e3561a',
            animal: '#d9a441',
            player: '#8fcf3c',
            vehicle: '#f5ebe2',
            self: '#f5ebe2',
        },
        amber: {
            bg: '#100c07',
            grid: '#241b0f',
            ring: '#3b2b16',
            below: 'rgba(163, 117, 45, 0.22)',
            wall: '#8c6223',
            above: 'rgba(219, 165, 72, 0.22)',
            door: '#f5b041',
            container: '#e6d07a',
            water: '#4f5d6b',
            foliage: '#6b7a2e',
            sweep: 'rgba(245, 176, 65, 0.20)',
            sweepLine: '#f5b041',
            zombie: '#ff6b35',
            animal: '#f5d061',
            player: '#b8e986',
            vehicle: '#fff1d0',
            self: '#fff1d0',
        },
        emerald: {
            bg: '#08100c',
            grid: '#112219',
            ring: '#1d3a2b',
            below: 'rgba(62, 138, 92, 0.22)',
            wall: '#2f6f4c',
            above: 'rgba(112, 207, 148, 0.22)',
            door: '#8fcf3c',
            container: '#d2f07a',
            water: '#235966',
            foliage: '#1f4a2e',
            sweep: 'rgba(143, 207, 60, 0.20)',
            sweepLine: '#8fcf3c',
            zombie: '#e3561a',
            animal: '#d9c252',
            player: '#8fcf3c',
            vehicle: '#e6f5ec',
            self: '#e6f5ec',
        },
        ice: {
            bg: '#080d12',
            grid: '#121e29',
            ring: '#1f3345',
            below: 'rgba(84, 132, 171, 0.22)',
            wall: '#3a6280',
            above: 'rgba(143, 198, 237, 0.22)',
            door: '#7cc6fe',
            container: '#8fcf3c',
            water: '#234a6e',
            foliage: '#4f7f5a',
            sweep: 'rgba(124, 198, 254, 0.20)',
            sweepLine: '#7cc6fe',
            zombie: '#e3561a',
            animal: '#e0c068',
            player: '#8fcf3c',
            vehicle: '#e8f4fc',
            self: '#e8f4fc',
        },
    };

    const api = { KIND, voxelKind, THEMES };
    if (typeof module !== 'undefined' && module.exports) module.exports = api;
    else root.D8RadarColors = api;
})(typeof window !== 'undefined' ? window : this);
