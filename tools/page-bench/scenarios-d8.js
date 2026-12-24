// The states of the d8 addons' pages, with the messages their client scripts send (see each client/main.lua).
const fs = require('fs'), path = require('path');
const res = path.join(__dirname, '../../resources');
const emotes = JSON.parse(fs.readFileSync(path.join(res, 'd8-emotes/data/emotes.json'), 'utf8'));
const categories = [...new Set(emotes.map((e) => e.category))];
const stations = [
    { id: 'example-groove', name: 'Example: Groove Salad (SomaFM)' }, { id: 'example-drone', name: 'Example: Drone Zone (SomaFM)' },
    { id: 'example-country', name: 'Example: Boot Liquor (SomaFM)' }, { id: 'example-paradise', name: 'Example: Radio Paradise' },
];
const channels = [
    { id: 'news', name: 'Clock & News', type: 'clock' }, { id: 'slides', name: 'Slides', type: 'slides' }, { id: 'music', name: 'Music video', type: 'video' },
];
const stops = Array.from({ length: 8 }, (_, i) => ({ i: i + 1, title: 'Stop ' + (i + 1), tag: 'Example' }));
module.exports = [
    { name: 'autosort-panel', resource: 'd8-autosort', steps: [{ post: { type: 'setPanelOpen', open: true, prefs: { mode: 'both', categories: {}, excludes: ['resourceWood'], protectedSlots: [1, 2] },
        categories: { ammo: { label: 'Ammo' }, medical: { label: 'Medical' }, food: { label: 'Food & Drink' }, resources: { label: 'Resources' }, tools: { label: 'Tools & Weapons' }, mods: { label: 'Mods & Books' } }, defaultExcludes: [] } }] },
    { name: 'autosort-toast', resource: 'd8-autosort', steps: [{ post: { type: 'toast', text: 'Sorted 42 items into 3 containers.', ok: true } }] },
    { name: 'buildassist-panel', resource: 'd8-buildassist', steps: [{ post: { type: 'open' } },
        { post: { type: 'state', reset: true, buildMode: true, panelOpen: true, mode: 'line', length: 8, canUndo: true, modes: ['line', 'fill', 'upgrade', 'rotate'] } },
        { post: { type: 'preview', data: { ok: true, mode: 'line', count: 8, template: 'Wood Frame', costs: [{ label: 'Wood', need: 16, have: 40 }, { label: 'Nails', need: 8, have: 2 }] } } }] },
    { name: 'christmas-welcome', resource: 'd8-christmas', steps: [{ post: { type: 'welcome', title: 'Merry Christmas Eve, Player1!', text: 'Listen for bells tonight. He flies low over anyone who is still awake.', seconds: 30 }, wait: 1200 }] },
    { name: 'christmas-page', resource: 'd8-christmas', steps: [{ post: { type: 'page', state: { active: true, force: 'auto', from: '12-01', to: '01-06', today: '12-24', clock: '12:00', phase: 'eve', days: 1, presents: 3, parts: [
        { id: 'welcome', title: 'Welcome', text: 'A greeting on the screen for everybody who joins.', on: true, try: 'Greet me' }, { id: 'chat', title: 'Chat lines', text: 'A friendly line in the chat now and then, never during a fight.', on: false, try: 'Say one now' },
        { id: 'airdrop', title: 'Air drop by sleigh', text: 'Santa\'s sleigh brings the air drop instead of the plane, and the crate is a big present. See it now with spawnairdrop in the console (F1).', on: true, fixed: true },
        { id: 'music', title: 'Carols', text: 'Our own carols from the speakers in the world, by d8-radio.', on: true, missing: 'needs d8-radio' }] } }, wait: 500 }] },
    { name: 'concrete-tooltip', resource: 'd8-concrete', steps: [{ post: { type: 'showCure', label: 'Concrete block', percent: 46, stage: 'Curing', remaining: '1 h 12 min', raining: true, canFinish: true, finishCommand: 'Hold E with a finishing tool' } }] },
    { name: 'crops-tooltip', resource: 'd8-crops', steps: [{ post: { type: 'showCrop', label: 'Corn', percent: 60, stageLabel: 'Growing (2 of 3)', timeLabel: 'about 1 day left', mature: false } }] },
    { name: 'doors-lockpick', resource: 'd8-doors', steps: [{ post: { type: 'openLockpick', token: 't1', pins: 3, sweetWidth: 0.16, sweetStart: 0.4, speed: 0.78, maxBreaks: 3, label: 'Iron door' } }] },
    { name: 'emotes-menu', resource: 'd8-emotes', steps: [{ post: { type: 'setOpen', open: true, emotes, categories, favourites: { slots: ['wave', 'salute', '', '', '', ''], starred: { wave: true } }, maxSlots: 6,
        favouriteKeys: ['NUMPAD1', 'NUMPAD2', 'NUMPAD3', 'NUMPAD4', 'NUMPAD5', 'NUMPAD6'], nativesAvailable: true } }, { post: { type: 'activeUpdated', active: 'wave', label: 'Wave' } }] },
    { name: 'map-demo', resource: 'd8-map', page: 'html/index.html?demo=1', settle: 1500 },
    { name: 'minimap-hud', resource: 'd8-minimap', steps: [{ post: { type: 'minimapSettings', prefs: {}, zoom: 1, waypoints: [] } }, { post: { type: 'minimapTick', x: 100, y: 40, z: -200, heading: 30, zoom: 1, blips: [], players: [] } }] },
    { name: 'minimap-drawer', resource: 'd8-minimap', steps: [{ post: { type: 'minimapTick', x: 100, y: 40, z: -200, heading: 30, zoom: 1 } }, { post: { type: 'setDrawerOpen', open: true, prefs: {}, zoom: 1, waypoints: [{ name: 'Home', x: 0, z: 0 }] } }] },
    { name: 'radar-hud', resource: 'd8-radar', steps: [{ post: { type: 'radarPrefs', prefs: {} } }, { post: { type: 'radarTick', x: 0, y: 40, z: 0, heading: 0 } }] },
    { name: 'radar-drawer', resource: 'd8-radar', steps: [{ post: { type: 'radarTick', x: 0, y: 40, z: 0, heading: 0 } }, { post: { type: 'setDrawerOpen', open: true, prefs: {} } }] },
    { name: 'radio-tuner', resource: 'd8-radio', steps: [{ post: { type: 'open', key: 'b1', mode: 'block', title: 'Radio', state: { on: true, station: 'example-groove', volume: 0.6 }, stations, maxVolume: 1 } }, { post: { type: 'status', playing: true, time: 63 } }] },
    { name: 'tv-remote', resource: 'd8-tv', steps: [{ post: { type: 'open', key: 't1', title: 'Television', fitted: false, state: { on: true, channel: 'news', volume: 0.5, face: 'north' }, channels, maxVolume: 1, screensSupported: true, audioSupported: true } }] },
    { name: 'tour-welcome', resource: 'd8-tour', steps: [{ post: { action: 'welcome', stops, intro: { kicker: 'Day8', title: 'Welcome to Day8', text: 'A short guided tour of what this server can do. It takes about four minutes.', keys: 'Space pauses · arrows go back and forward · Esc leaves' },
        outro: { kicker: 'That was the tour', title: 'Thanks for watching', text: 'Start your own server.', url: 'day8.gg', lines: [{ label: 'Install', code: 'ensure d8-tour' }] } } }] },
    { name: 'tour-stop', resource: 'd8-tour', steps: [{ post: { action: 'welcome', stops, intro: {}, outro: {} } }, { post: { action: 'stop', i: 3, total: 8, tag: 'Build', title: 'Concrete that cures', text: 'Fresh concrete is weak for a while and gets its full strength as it cures, faster in the sun and slower in the rain.' } },
        { post: { action: 'view', n: 1, total: 2, seconds: 8 } }] },
    { name: 'weight-hud', resource: 'd8-weight', steps: [{ post: { type: 'weight', show: true, kg: 38.5, cap: 45, tier: 'heavy', position: 'bottom-right' } }] },
];
