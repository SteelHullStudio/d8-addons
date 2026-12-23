// The states of the ORP pages (resources/[orp]/<name>/html), with the messages their client scripts send
// (see each client/main.lua and the server payload builders they forward).
//
// Notes:
// - Every page gets a plain scene behind it (a dark gradient on <html>): in the game the world is behind the page,
//   here a transparent page would show white. It changes no sizes.
// - The bench answers every NUI callback with {}. One page needs a real answer to show its data:
//   orp-admin's item grid comes from the queryItems / getGroups callbacks (the client reads the game's item list),
//   so the admin scenarios answer those two from a small sample list in the page (a fetch wrapper, see adminCatalog).
//   Item icons (__day8_icons, orp-hud / orp-identity / orp-admin) stay missing: the pages show their placeholders.
//   The HUD compass shows no blips (its __day8_blips poll answers {}); the minimap gets its two blips by message.
// - The pages' own "ready" callbacks get {} instead of the config the client sends back, so every scenario posts
//   that config message itself (the values of each config.default.lua).
// - orp-identity runs with liveModel true as in the game (Day8 has SetCharacterPreview): the 3D model is drawn by the
//   game behind the page, so the stage on the right of the creator is empty here.
// - Not reached: the casino's spinning animations (roulette wheel, slot reels, dice roll) and the results that follow
//   (they need a gameAction answer from the server, the page waits for orp-casino:result); the electrician's craft
//   progress bar is shown, the rest of a craft is the server's. Hover-only states (the admin item tooltip, the
//   identity kit tooltip) are not shown: the bench has no mouse.
'use strict';

const scene = { eval: "document.documentElement.style.background = 'linear-gradient(180deg, #6f7d84 0%, #4d5a52 45%, #2f3529 100%)'; document.documentElement.style.minHeight = '100%'" };
const click = (sel) => ({ eval: `document.querySelector(${JSON.stringify(sel)}).click()`, wait: 250 });

// ---------- orp-admin ----------
const adminItems = [
    ['gunHandgunT1Pistol', 'Pistol', 1, true, 'Ammo/Weapons'], ['gunRifleT3SniperRifle', 'Sniper Rifle', 1, true, 'Ammo/Weapons'],
    ['ammo9mmBulletBall', '9mm Ammo', 300, false, 'Ammo/Weapons'], ['ammo762mmBulletFMJSteel', '7.62mm Ammo (Steel FMJ)', 300, false, 'Ammo/Weapons'],
    ['meleeToolRepairT1ClawHammer', 'Claw Hammer', 1, true, 'Tools/Traps'], ['meleeToolAxeT2SteelAxe', 'Steel Fireaxe', 1, true, 'Tools/Traps'],
    ['meleeToolSalvageT1Wrench', 'Wrench', 1, true, 'Tools/Traps'], ['meleeToolShovelT1IronShovel', 'Iron Shovel', 1, true, 'Tools/Traps'],
    ['resourceWood', 'Wood', 500, false, 'Resources'], ['resourceForgedIron', 'Forged Iron', 1000, false, 'Resources'],
    ['resourceNail', 'Nails', 1000, false, 'Resources'], ['resourceMechanicalParts', 'Mechanical Parts', 500, false, 'Resources'],
    ['resourceDuctTape', 'Duct Tape', 500, false, 'Resources'], ['resourceRepairKit', 'Repair Kit', 100, false, 'Resources'],
    ['resourceElectricParts', 'Electrical Parts', 500, false, 'Resources'], ['resourceConcreteMix', 'Concrete Mix', 1000, false, 'Resources'],
    ['foodCanChili', 'Can of Chili', 50, false, 'Food/Cooking'], ['foodBakedPotato', 'Baked Potato', 50, false, 'Food/Cooking'],
    ['drinkJarBoiledWater', 'Jar of Boiled Water', 50, false, 'Food/Cooking'], ['foodMeatStew', 'Meat Stew', 50, false, 'Food/Cooking'],
    ['medicalFirstAidKit', 'First Aid Kit', 10, false, 'Science'], ['medicalFirstAidBandage', 'First Aid Bandage', 25, false, 'Science'],
    ['drugAntibiotics', 'Antibiotics', 10, false, 'Science'], ['drugPainkillers', 'Painkillers', 10, false, 'Science'],
    ['bookArmorySchematic', 'The Armory: Shotgun Schematic', 1, false, 'Books'], ['modGunScopeSmall', 'Small Scope Mod', 1, true, 'Mods'],
    ['cobblestoneShapes', 'Cobblestone Block', 500, false, 'Building', true], ['concreteShapes', 'Concrete Block', 500, false, 'Building', true],
    ['woodShapes', 'Wood Frame', 500, false, 'Building', true], ['steelShapes', 'Steel Block', 500, false, 'Building', true],
    ['cntStorageChest', 'Storage Chest', 1, false, 'Decor/Miscellaneous', true], ['cntWorkbench', 'Workbench', 1, false, 'Decor/Miscellaneous', true],
    ['decoSofaLeatherModern', 'Modern Leather Sofa', 1, false, 'Decor/Miscellaneous', true], ['lightCeilingLight01', 'Ceiling Light', 1, false, 'Decor/Miscellaneous', true],
    ['terrDirt', 'Dirt', 500, false, 'Building', true, true], ['devBlockTestEntity', 'Dev Test Entity Block', 1, false, 'Building', true, true],
].map(([name, label, stack, quality, group, isBlock, isDev]) => ({
    name, label, icon: name, stack, quality, groups: [group], isBlock: !!isBlock, isDev: !!isDev, value: stack > 1 ? 12 : 640,
    description: `${label}. A sample item for the page bench, with a description long enough to fill the tooltip.`,
}));
const adminGroups = [
    { id: 'Building', label: 'Building', count: 1840 }, { id: 'Resources', label: 'Resources', count: 96 }, { id: 'Tools/Traps', label: 'Tools/Traps', count: 74 },
    { id: 'Ammo/Weapons', label: 'Ammo/Weapons', count: 212 }, { id: 'Food/Cooking', label: 'Food/Cooking', count: 88 }, { id: 'Science', label: 'Science', count: 41 },
    { id: 'Books', label: 'Books', count: 63 }, { id: 'Mods', label: 'Mods', count: 57 }, { id: 'Decor/Miscellaneous', label: 'Decor/Miscellaneous', count: 930 },
    { id: 'Special Items', label: 'Special Items', count: 12 }, { id: 'Outpost Roleplay', label: 'Outpost Roleplay', count: 31 },
];
// What the client's queryItems / getGroups callbacks answer (client/main.lua runQuery, capGroups)
const adminCatalog = { eval: `(() => {
  const items = ${JSON.stringify(adminItems)}, groups = ${JSON.stringify(adminGroups)};
  const real = window.fetch.bind(window);
  const reply = (o) => Promise.resolve(new Response(JSON.stringify(o), { status: 200, headers: { 'Content-Type': 'application/json' } }));
  window.fetch = (url, opts) => {
    const name = String(url).split('/').pop();
    if (name === 'queryItems') {
      const d = JSON.parse((opts && opts.body) || '{}');
      let list = items.filter((i) => (d.includeDev || !i.isDev) && (!d.group || i.groups.includes(d.group))
        && (d.filterType !== 'items' || !i.isBlock) && (d.filterType !== 'blocks' || i.isBlock)
        && (!d.search || (i.label + i.name).toLowerCase().includes(String(d.search).toLowerCase())));
      if (d.favoritesOnly) list = list.filter((i) => (d.favoriteIds || []).includes(i.name));
      if (d.recentOnly) list = list.filter((i) => (d.recentIds || []).includes(i.name));
      const off = d.offset || 0, lim = d.limit || 72;
      return reply({ ok: true, items: list.slice(off, off + lim), total: list.length, source: 'native' });
    }
    if (name === 'getGroups') return reply({ ok: true, groups });
    return real(url, opts);
  };
})()` };
const adminPlayers = [
    { source: 1, steamName: 'OutpostAdmin', charName: 'Marguerite Vandenberg', steamId: '76561198000000001', job: 'police', jobLabel: 'Police', grade: 4, gradeLabel: 'Chief', cash: 1240, bank: 48210, isStaff: true },
    { source: 3, steamName: 'xX_Wasteland_Wanderer_Xx', charName: 'Bartholomew Okonkwo-Reyes', steamId: '76561198000000003', job: 'electrician', jobLabel: 'Electrician', grade: 2, gradeLabel: 'Journeyman', cash: 380, bank: 9120, isStaff: false },
    { source: 7, steamName: 'Nadia', charName: 'Nadia Kowalczyk', steamId: '76561198000000007', job: 'railways', jobLabel: 'Railways', grade: 1, gradeLabel: 'Driver', cash: 75, bank: 1400, isStaff: false },
    { source: 12, steamName: 'deckplayer', charName: 'Teodor Lindqvist', steamId: '76561198000000012', job: 'unemployed', jobLabel: 'Unemployed', grade: 0, gradeLabel: '', cash: 0, bank: 250, isStaff: false },
    { source: 15, steamName: 'MedicMaria', charName: 'Maria-Josefina Albuquerque', steamId: '76561198000000015', job: 'ambulance', jobLabel: 'EMS', grade: 3, gradeLabel: 'Paramedic', cash: 920, bank: 22740, isStaff: true },
    { source: 21, steamName: 'Hank', charName: 'Hank Mercer', steamId: '76561198000000021', job: 'mechanic', jobLabel: 'Mechanic', grade: 1, gradeLabel: 'Apprentice', cash: 4310, bank: 610, isStaff: false },
];
const now = Math.floor(Date.now() / 1000);
const adminReports = [
    { id: 41, source: 3, name: 'Bartholomew Okonkwo-Reyes', text: 'My car fell through the road near the Diersville bank and is stuck under the map. Can someone get it out?', time: now - 240, online: true },
    { id: 42, source: 12, name: 'Teodor Lindqvist', text: 'Someone keeps shooting new players at the train station spawn, three times in ten minutes.', time: now - 1260, online: true, claimedName: 'Marguerite Vandenberg' },
    { id: 43, source: 9, name: 'Ellie Saint-Clair', text: 'Lost my whole backpack after the server restart, it had my starter kit in it.', time: now - 5400, online: false },
    { id: 44, source: 21, name: 'Hank Mercer', text: 'The garage door at the mechanic shop does not open for anyone with the job.', time: now - 86400 * 2, online: true },
];
const adminJobs = [
    { id: 'ambulance', label: 'EMS', grades: [{ grade: 0, label: 'Trainee' }, { grade: 1, label: 'EMT' }, { grade: 3, label: 'Paramedic' }] },
    { id: 'electrician', label: 'Electrician', grades: [{ grade: 1, label: 'Apprentice' }, { grade: 2, label: 'Journeyman' }, { grade: 3, label: 'Master' }] },
    { id: 'police', label: 'Police', grades: [{ grade: 0, label: 'Cadet' }, { grade: 1, label: 'Officer' }, { grade: 4, label: 'Chief' }] },
    { id: 'unemployed', label: 'Unemployed', grades: [{ grade: 0, label: 'Unemployed' }] },
];
const adminOpen = (tab) => ({
    action: 'open', tab, selfId: 1, perms: { staff: true, admin: true, spawn: true }, players: adminPlayers, reports: adminReports, jobs: adminJobs,
    weather: { available: true, presets: ['clear', 'rain', 'storm', 'fog', 'snow', 'blizzard', 'sandstorm'] }, selfSafe: true,
    config: { pageSize: 72, maxSpawnCount: 10000, defaultBanDuration: '7d' }, keys: ['F2', 'F3'], hasNativeCatalog: true,
});

// ---------- orp-casino ----------
const card = (r, s) => ({ r, s });
const casinoOpen = (tab) => ({
    action: 'open', casinoName: 'Outpost Grand Casino', currency: '$', chipRate: 1, cashoutFeePercent: 2, tab, playerName: 'Marguerite Vandenberg',
    balances: { chips: 12450, cash: 3820, bank: 48210 }, jackpot: 184320,
    recentWins: [
        { player: 'Bartholomew Okonkwo-Reyes', game: 'slots', payout: 184000, bet: 100, label: 'Triple Vault JACKPOT', jackpot: true, time: '21:42' },
        { player: 'Nadia Kowalczyk', game: 'roulette', payout: 17500, bet: 500, label: 'Straight 17', jackpot: false, time: '21:30' },
        { player: 'Hank Mercer', game: 'vault', payout: 8500, bet: 1000, label: 'Vault cracked (5/5)', jackpot: false, time: '21:12' },
        { player: 'Maria-Josefina Albuquerque', game: 'poker', payout: 6250, bet: 250, label: 'Four of a Kind', jackpot: false, time: '20:58' },
        { player: 'Teodor Lindqvist', game: 'blackjack', payout: 3750, bet: 1500, label: 'Blackjack 3:2', jackpot: false, time: '20:41' },
        { player: 'Marguerite Vandenberg', game: 'craps', payout: 2400, bet: 1200, label: 'Pass line', jackpot: false, time: '20:17' },
    ],
    limits: { minBet: 10, maxBet: 5000, maxBuyChips: 250000, maxCashoutChips: 250000 },
    games: {
        blackjack: {
            phase: 'player', activeHand: 2, dealer: [card('9', 'D'), { hidden: true }], dealerTotal: 9, canDouble: true, canSplit: false,
            hands: [{ cards: [card('8', 'H'), card('3', 'C'), card('K', 'S')], bet: 500, total: 21, soft: false, status: 'stood', payout: 0 },
                { cards: [card('8', 'D'), card('A', 'C')], bet: 500, total: 19, soft: true, status: 'playing', payout: 0 }],
            lastBet: 500, lastPayout: 0, message: 'Hand 2: Hit, Stand or Double.', minBet: 25, maxBet: 5000,
        },
        roulette: {
            wheel: [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26],
            history: [17, 0, 32, 5, 26, 11, 30, 8, 19, 3, 22, 14].map((n) => ({ number: n, color: n === 0 ? 'green' : [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36].includes(n) ? 'red' : 'black' })),
            minBet: 10, maxBet: 2500, maxTotalBet: 10000,
        },
        slots: { jackpot: 184320, minBet: 10, maxBet: 1000, jackpotFullMinBet: 50, freeSpins: 3, freeSpinBet: 100 },
        poker: {
            phase: 'draw', hand: [card('J', 'H'), card('7', 'S'), card('J', 'C'), card('2', 'D'), card('Q', 'H')], held: [false, false, false, false, false],
            bet: 250, rank: 'jacks_or_better', rankLabel: 'Jacks or Better', payout: 0, message: 'Select cards to HOLD, then press Draw.',
            paytable: { royal_flush: 250, straight_flush: 50, four_of_a_kind: 25, full_house: 9, flush: 6, straight: 4, three_of_a_kind: 3, two_pair: 2, jacks_or_better: 1 },
            minBet: 25, maxBet: 2500,
        },
        craps: {
            point: 6, bets: { pass: 500, dontPass: 0, come: 250, field: 100 }, comePoints: [{ point: 8, amount: 250 }, { point: 10, amount: 100 }], totalBet: 1200,
            lastDice: [4, 2], lastSum: 6, lastPayout: 0, message: 'Point is 6. Roll a 6 again before a 7 to win the Pass line.', minBet: 25, maxBet: 5000, maxTotalBet: 10000,
        },
        vault: {
            phase: 'cracking', bet: 500, stage: 2, maxStages: 5, dialsPerTumbler: 4, multipliers: [1.35, 1.95, 2.95, 4.75, 8.5], currentMultiplier: 1.95,
            potentialPayout: 975, history: [{ stage: 1, dial: 3, ok: true }, { stage: 2, dial: 1, ok: true }], lastPayout: 0, tripped: false,
            message: 'Tumbler 2 cleared. Pick a dial for tumbler 3, or cash out 975 chips.', minBet: 50, maxBet: 5000, jackpotSharePercent: 15, jackpotMinBet: 250, jackpot: 184320,
        },
    },
});

// ---------- orp-chat ----------
const chatConfig = { action: 'config', enabled: true, maxLines: 80, fade: 12, maxLength: 250, history: 30 };
const chatLines = [
    { text: '[9aa1ab](OOC) OutpostAdmin: Server restart in 30 minutes, park your vehicles in a garage.[-]' },
    { text: '[f5ebe2]Marguerite Vandenberg[-]: [eceef1]Anyone at the bank? I need a hand with the vault door.[-]' },
    { text: '[c58af9]* Bartholomew Okonkwo-Reyes wipes the dust off his jacket and checks his watch[-]' },
    { text: '[f5ebe2]Bartholomew Okonkwo-Reyes[-]: [eceef1]On my way, two minutes. Bring the drill, the old one broke yesterday.[-]' },
    { text: '[8ab4f8]* The street lights along Bank Street flicker and go out ((Nadia Kowalczyk))[-]' },
    { text: 'Wait a moment before the next OOC message.', channel: 'system' },
    { text: '[f5ebe2]Teodor Lindqvist[-]: [eceef1]Is the job centre open at night? I just got here.[-]' },
    { text: '[9aa1ab](OOC) deckplayer: how do I open the map on the deck?[-]' },
];

// ---------- orp-electrician ----------
const pos = (x, z) => ({ x, y: 62, z });
const elecShow = (tab) => ({
    action: 'show', tab, currency: '$', key: 'F10',
    player: { charId: 'char:3', isElectrician: true, onDuty: true, grade: 2, gradeLabel: 'Journeyman Electrician', canControlGrid: true, canControlProperty: true, nearWorkshop: true, crafting: false },
    grid: {
        enabled: true, mode: 'a16', substationsOnline: 4, substationsTotal: 5, activeFaults: 3, windFeeds: 2, trippedBreakers: 1,
        plant: { label: 'Navezgane Municipal Power Plant', on: true, outputWatts: 61200, capacityWatts: 80000, demandWatts: 58900, fuelPercent: 38, storedWh: 152000, capacityWh: 400000, shedding: false, pos: pos(-210, 520) },
        substations: [
            { id: 'sub_southwest', label: 'Southwest Substation (Bank St)', district: 'Diersville West', online: true, tripped: false, loadPercent: 72, demandWatts: 13000, rating: 18000, windFeeds: 1, pos: pos(-1620, 1760) },
            { id: 'sub_east', label: 'Diersville Substation (Hospital)', district: 'Diersville East', online: true, tripped: false, loadPercent: 91, demandWatts: 18200, rating: 20000, pos: pos(1120, 700) },
            { id: 'sub_north', label: 'North Station Substation', district: 'Station Quarter', online: false, tripped: true, loadPercent: 0, demandWatts: 0, rating: 15000, pos: pos(-330, 1870) },
            { id: 'sub_south', label: 'South Commercial Substation', district: 'South Motel Strip', online: true, tripped: false, loadPercent: 44, demandWatts: 6600, rating: 15000, windFeeds: 1, pos: pos(890, -1870) },
            { id: 'sub_central', label: 'Central Industrial Substation', district: 'Crossroads Industrial', online: true, tripped: false, loadPercent: 58, demandWatts: 11600, rating: 20000, pos: pos(110, 355) },
        ],
    },
    faults: [
        { id: 118, label: 'Blown Substation Fuse', status: 'open', district: 'Station Quarter', reward: 650, repairItem: 'Fuse & Breaker Repair Kit', repairItemCount: 1, description: 'The North Station Substation tripped after a surge and needs a new fuse.', pos: pos(-330, 1870) },
        { id: 119, label: 'Overheated Transformer', status: 'claimed', district: 'Diersville East', reward: 900, repairItem: 'Wire Tool', repairItemCount: 1, description: 'Hospital Feeder Transformer runs hot at 91% load.', claimedName: 'Bartholomew Okonkwo-Reyes', pos: pos(1110, 710) },
        { id: 121, label: 'Broken Streetlight Relay', status: 'open', district: 'Diersville West', reward: 300, description: 'Bank Street Lamp North stays dark at night.', pos: pos(-1650, 1780) },
    ],
    workOrders: [
        { id: 52, typeLabel: 'Wire Property to City Grid', status: 'open', requesterId: 'char:7', requesterName: 'Nadia Kowalczyk', fee: 600, notes: 'Farmhouse north of the crossroads, the one with the red barn. Needs a panel too.', pos: pos(140, 610) },
        { id: 53, typeLabel: 'Install Dusk-to-Dawn Lighting', status: 'claimed', requesterId: 'char:21', requesterName: 'Hank Mercer', fee: 400, claimedName: 'Bartholomew Okonkwo-Reyes', notes: 'Mechanic shop front and the yard behind it.', pos: pos(860, -1820) },
    ],
    orderTypes: [
        { id: 'parts_delivery', label: 'Electrical Parts Delivery', suggestedFee: 300 }, { id: 'install_panel', label: 'Install Electrical Panel', suggestedFee: 450 },
        { id: 'dusk_lighting', label: 'Install Dusk-to-Dawn Lighting', suggestedFee: 400 }, { id: 'upgrade_breaker', label: 'Upgrade Property Breaker Tier', suggestedFee: 750 },
        { id: 'wire_property', label: 'Wire Property to City Grid', suggestedFee: 600 },
    ],
    workshop: [
        { id: 'wire_tool', label: 'Wire Tool', count: 1, minGrade: 1, unlocked: true, category: 'Tools', canCraft: true, ingredients: [{ item: 'Forged Iron', have: 12, need: 4 }, { item: 'Electrical Parts', have: 9, need: 3 }] },
        { id: 'repair_kit', label: 'Fuse & Breaker Repair Kit', count: 2, minGrade: 1, unlocked: true, category: 'Repair', canCraft: false, ingredients: [{ item: 'Electrical Parts', have: 9, need: 6 }, { item: 'Duct Tape', have: 1, need: 2 }, { item: 'Forged Iron', have: 12, need: 2 }] },
        { id: 'wall_switch', label: 'Wall Switch', count: 4, minGrade: 1, unlocked: true, category: 'Devices', canCraft: true, ingredients: [{ item: 'Electrical Parts', have: 9, need: 1 }, { item: 'Polymers', have: 20, need: 2 }] },
        { id: 'timer_relay', label: 'Timer Relay', count: 1, minGrade: 2, unlocked: true, category: 'Devices', canCraft: true, ingredients: [{ item: 'Electrical Parts', have: 9, need: 4 }, { item: 'Mechanical Parts', have: 6, need: 2 }] },
        { id: 'solar_bank', label: 'Solar Bank', count: 1, minGrade: 3, unlocked: false, category: 'Generation', canCraft: false, ingredients: [{ item: 'Steel', have: 4, need: 20 }, { item: 'Electrical Parts', have: 9, need: 15 }, { item: 'Solar Cell', have: 0, need: 4 }] },
    ],
    customers: [
        { id: 'prop_12', label: 'Bungalow, Bank Street 12', connected: true, cut: false, residentName: 'Marguerite Vandenberg', substationLabel: 'Southwest Substation (Bank St)', watts: 180, dayKwh: 3.4, tier: 'standard', tierLabel: 'Standard Residential', tierWatts: 250, pos: pos(-1600, 1790) },
        { id: 'prop_31', label: 'Mercer Auto Repair & Towing', connected: true, cut: false, residentName: 'Hank Mercer', substationLabel: 'South Commercial Substation', watts: 690, dayKwh: 14.8, tier: 'commercial', tierLabel: 'Commercial Service', tierWatts: 750, pos: pos(860, -1820) },
        { id: 'prop_44', label: 'Farmhouse, North Crossroads', connected: false, cut: false, residentName: 'Nadia Kowalczyk', substationLabel: 'Central Industrial Substation', watts: 0, dayKwh: 0, tier: 'standard', tierLabel: 'Standard Residential', tierWatts: 250, pos: pos(140, 610) },
        { id: 'prop_51', label: 'Apartment 3B, Station Street', connected: true, cut: true, residentName: 'Teodor Lindqvist', substationLabel: 'North Station Substation', watts: 0, dayKwh: 1.2, tier: 'standard', tierLabel: 'Standard Residential', tierWatts: 250, pos: pos(-325, 1880) },
    ],
    breakerTiers: [
        { id: 'standard', label: 'Standard Residential', watts: 250, upgradeCost: 0, minGrade: 1 },
        { id: 'commercial', label: 'Commercial Service', watts: 750, upgradeCost: 1500, minGrade: 2 },
        { id: 'industrial', label: 'Industrial Three-Phase', watts: 2000, upgradeCost: 4500, minGrade: 3 },
    ],
});

// ---------- orp-hud ----------
const hudConfig = { action: 'config', vitals: true, compass: true, money: true, hideVanilla: true, temperature: true, clock: 24, unit: 'C', low: 0.25 };
const hudStats = { action: 'stats', stats: { health: 84, maxHealth: 100, stamina: 61, maxStamina: 100, food: 22, maxFood: 100, water: 70, maxWater: 100, temperature: 71 } };
const hudLocation = { action: 'location', location: { heading: 300, biome: 'pine_forest', poi: 'Diersville Bank', day: 12, hour: 14, minute: 5, x: 1204, z: 873 } };
const hudConditions = { action: 'conditions', list: [
    { name: 'sprainedLeg', label: 'Sprained Leg', kind: 'injury', icon: 'medicalSplint', left: 240 },
    { name: 'infection', label: 'Infection', kind: 'illness', icon: 'drugAntibiotics', stage: 2, maxStage: 4, left: 900, hurts: true },
    { name: 'bleeding', label: 'Bleeding', kind: 'injury', icon: 'medicalFirstAidBandage', treated: true },
] };

// ---------- orp-identity ----------
const appearance = {
    races: [{ id: 'White', label: 'Light', color: '#e8c4a8' }, { id: 'Asian', label: 'Warm', color: '#d9ad7c' }, { id: 'Native', label: 'Tan', color: '#a86e48' }, { id: 'Black', label: 'Deep', color: '#5b3a29' }],
    variants: [1, 2, 3, 4],
    eyeColors: [
        { id: 'Blue02', label: 'Light blue', color: '#7aa6d6' }, { id: 'Blue05', label: 'Blue', color: '#4a7fbd' }, { id: 'Gray02', label: 'Grey', color: '#8a959d' },
        { id: 'Green05', label: 'Green', color: '#5f8a5a' }, { id: 'Green07', label: 'Dark green', color: '#43684a' }, { id: 'Hazel02', label: 'Hazel', color: '#8c6a3f' },
        { id: 'Brown02', label: 'Light brown', color: '#7a5232' }, { id: 'Brown05', label: 'Brown', color: '#5e3b23' }, { id: 'Brown07', label: 'Dark brown', color: '#3a2416' },
    ],
    hair: [
        { id: 'buzzcut', label: 'Buzz cut' }, { id: 'small_fro', label: 'Small fro' }, { id: 'afro_curly', label: 'Curly afro' }, { id: 'comb_over', label: 'Comb over' },
        { id: 'dreads', label: 'Dreads' }, { id: 'pixie_cut', label: 'Pixie cut' }, { id: 'ponytail', label: 'Ponytail' }, { id: 'midpart_short', label: 'Middle part, short' },
        { id: 'midpart_mid', label: 'Middle part' }, { id: 'midpart_shoulder', label: 'Shoulder length' }, { id: 'midpart_long', label: 'Long' },
        { id: 'midpart_karen_messy', label: 'Messy bob' }, { id: 'sidepart_short', label: 'Side part, short' }, { id: 'sidepart_mid', label: 'Side part' },
        { id: 'sidepart_long', label: 'Side part, long' }, { id: 'slicked_back', label: 'Slicked back' }, { id: 'slicked_back_long', label: 'Slicked back, long' },
    ],
    hairColors: [
        { id: '02 Dark Blond', label: 'Dark blond', color: '#a8864f' }, { id: '03 LightBrown', label: 'Light brown', color: '#7a5634' }, { id: '04 Brown', label: 'Brown', color: '#5b3d24' },
        { id: '05 DarkBrown', label: 'Dark brown', color: '#3b2717' }, { id: '06 Black', label: 'Black', color: '#17130f' }, { id: '07 Gray', label: 'Grey', color: '#8f8f8f' },
        { id: '08 White', label: 'White', color: '#e3e0da' }, { id: '10 Red 1', label: 'Red', color: '#8e3a1e' },
    ],
    mustache: [0, 1, 2, 3, 5], chops: [0, 1, 3, 4], beard: [0, 1, 2, 3, 4],
    outfits: {
        body: [{ id: 'LumberJack', label: 'Lumberjack' }, { id: 'Nerd', label: 'Nerd' }, { id: 'Ranger', label: 'Ranger' }, { id: 'Fiber', label: 'Fiber' }, { id: 'Commando', label: 'Commando' },
            { id: 'Miner', label: 'Miner' }, { id: 'Biker', label: 'Biker' }, { id: 'Scavenger', label: 'Scavenger' }, { id: 'Nomad', label: 'Nomad' }, { id: 'Fitness', label: 'Fitness' }],
        hands: [{ id: 'LumberJack', label: 'Work gloves' }, { id: 'Commando', label: 'Tactical gloves' }, { id: 'Biker', label: 'Biker gloves' }],
        feet: [{ id: 'LumberJack', label: 'Work boots' }, { id: 'Fitness', label: 'Trainers' }, { id: 'Biker', label: 'Biker boots' }, { id: 'Ranger', label: 'Ranger boots' }],
    },
};
// As client/main.lua describeKits sends them (labels from GetItemInfo)
const kitItem = (name, label, count, quality) => ({ name, count, quality, label, icon: name, description: `${label}: part of the starter pack.`, stack: count > 1 ? 50 : 1 });
const kits = {
    claimed: {},
    packs: [
        { id: 'survivor', label: 'Survivor', description: 'Food, water and a knife to get through the first days on your own.', suits: ['Everyone', 'Gathering jobs'], money: 150,
            items: [kitItem('meleeWpnBladeT1HuntingKnife', 'Hunting Knife', 1, 2), kitItem('meleeToolTorch', 'Torch', 1), kitItem('drinkJarBoiledWater', 'Jar of Boiled Water', 4), kitItem('foodCanChili', 'Can of Chili', 2), kitItem('foodCanBeef', 'Can of Beef', 1), kitItem('medicalFirstAidBandage', 'First Aid Bandage', 2)] },
        { id: 'builder', label: 'Builder', description: 'A hammer and the first wood, nails and iron for a home or a shop front.', suits: ['Housing', 'Construction'], money: 50,
            items: [kitItem('meleeToolRepairT1ClawHammer', 'Claw Hammer', 1, 2), kitItem('resourceWood', 'Wood', 100), kitItem('resourceNail', 'Nails', 50), kitItem('resourceForgedIron', 'Forged Iron', 20), kitItem('drinkJarBoiledWater', 'Jar of Boiled Water', 2), kitItem('foodCanBeef', 'Can of Beef', 1)] },
        { id: 'medic', label: 'Medic', description: 'Bandages, splints and medicine to patch yourself and others up.', suits: ['EMS', 'Helping others'], money: 75,
            items: [kitItem('medicalFirstAidKit', 'First Aid Kit', 2), kitItem('medicalFirstAidBandage', 'First Aid Bandage', 6), kitItem('medicalSplint', 'Splint', 2), kitItem('drugPainkillers', 'Painkillers', 3), kitItem('drugAntibiotics', 'Antibiotics', 2), kitItem('drinkJarBoiledWater', 'Jar of Boiled Water', 2)] },
        { id: 'farmer', label: 'Farmer', description: 'Seeds, a shovel and a meal to start your own field.', suits: ['Farming', 'Cooking'], money: 75,
            items: [kitItem('meleeToolShovelT1IronShovel', 'Iron Shovel', 1, 2), kitItem('plantedCorn1', 'Corn Seed', 6), kitItem('plantedPotato1', 'Potato Seed', 6), kitItem('plantedBlueberry1', 'Blueberry Seed', 4), kitItem('drinkJarBoiledWater', 'Jar of Boiled Water', 3), kitItem('foodBakedPotato', 'Baked Potato', 2)] },
        { id: 'mechanic', label: 'Mechanic', description: 'A wrench, repair kits and parts to keep the city\'s vehicles running.', suits: ['Mechanic', 'Vehicles'], money: 50,
            items: [kitItem('meleeToolSalvageT1Wrench', 'Wrench', 1, 2), kitItem('resourceRepairKit', 'Repair Kit', 3), kitItem('resourceMechanicalParts', 'Mechanical Parts', 6), kitItem('resourceDuctTape', 'Duct Tape', 4), kitItem('resourceSpring', 'Spring', 4), kitItem('drinkJarBoiledWater', 'Jar of Boiled Water', 2)] },
    ],
};
const look = { male: false, appearance: { race: 'Asian', variant: 2, eyeColor: 'Green05', hair: 'ponytail', hairColor: '04 Brown' }, body: { weight: 0, height: 10, muscle: 5 }, clothing: { body: 'Ranger' } };
const identityOpen = (extra) => ({
    action: 'open', server: 'Outpost Roleplay | Serious RP | Whitelisted', maxSlots: 4, liveModel: true, mustChoose: true, kits,
    options: appearance, rules: { nameMin: 2, nameMax: 20, minAge: 18, maxAge: 90, year: 2026 },
    slots: [
        { slot: 1, name: 'Marguerite Vandenberg', job: 'Police', grade: 'Chief', cash: 1240, bank: 48210, lastPlayed: now - 3 * 3600, playtime: 4260, look },
        { slot: 2, name: 'Bartholomew Okonkwo-Reyes', job: 'Electrician', grade: 'Journeyman', cash: 380, bank: 9120, lastPlayed: now - 86400 * 4, playtime: 1830, look: { ...look, male: true } },
        { slot: 3, name: 'Teodor Lindqvist', job: 'Unemployed', cash: 0, bank: 250, lastPlayed: 0, playtime: 0, look: { ...look, male: true } },
        { slot: 4, empty: true },
    ],
    selected: 1,
    ...extra,
});
// Fills the identity step (names, date of birth) the way a player does: typing and picking from the page's own dropdowns
const identityFill = { eval: `(() => {
  const type = (id, v) => { const i = document.getElementById(id); i.value = v; i.dispatchEvent(new Event('input', { bubbles: true })); };
  type('f-firstname', 'Anneliese'); type('f-lastname', 'Okonkwo-Reyes');
  const pick = (id, label) => { document.getElementById(id).click(); [...document.querySelectorAll('.dd-list .dd-item')].find((b) => b.textContent === label).click(); };
  pick('f-day', '14'); pick('f-month', 'September'); pick('f-year', '1994');
  [...document.querySelectorAll('.gender button')][1].click();
})()`, wait: 250 };
const next = (n) => Array.from({ length: n }, () => click('#next'));

// ---------- orp-minimap ----------
const R = 28, S = R * 2 + 1, cx = 1204, cz = 873;
const level = new Array(S * S).fill(0);
const set = (dx, dz, v) => { const c = dx + R, r = dz + R; if (c >= 0 && c < S && r >= 0 && r < S) level[r * S + c] = v; };
const house = (x0, z0, w, d, door) => {
    for (let x = x0; x < x0 + w; x++) { set(x, z0, 1); set(x, z0 + d - 1, 1); }
    for (let z = z0; z < z0 + d; z++) { set(x0, z, 1); set(x0 + w - 1, z, 1); }
    set(door[0], door[1], 2);
};
house(4, 3, 9, 7, [8, 3]); house(-14, 6, 7, 8, [-8, 9]); house(-6, -16, 12, 6, [0, -11]); house(16, 10, 8, 6, [19, 10]);
for (let x = 14; x < 22; x++) for (let z = -12; z < -6; z++) if ((x - 18) ** 2 + (z + 9) ** 2 < 12) set(x, z, 3);
for (let i = 0; i < 90; i++) set(((i * 37) % S) - R, ((i * 61) % S) - R, 4);
set(6, 6, 5); set(-10, 9, 5);
const voxels = { cx, cz, size: S, radius: R, levels: [level], entities: [{ x: cx - 9, z: cz + 4, player: true }, { x: cx + 12, z: cz - 3, player: true }] };

// ---------- orp-notify ----------
const notifyConfig = { action: 'config', position: 'top-left', max: 5 };

// ---------- orp-power ----------
const powerShow = {
    action: 'show', key: '-1612,82,1790', closeKey: 'F6', name: 'Bungalow, Bank Street 12', live: true, canEdit: true, hideWires: false,
    limits: { circuits: 8, perCircuit: 24, radius: 14 },
    circuits: [
        { id: 'c1', name: 'Living room and kitchen', on: true, lamps: 6, switches: 2, timer: null },
        { id: 'c2', name: 'Porch and garden path', on: false, lamps: 3, switches: 0, timer: { on: 'dusk', off: 'dawn' } },
        { id: 'c3', name: 'Workshop', on: true, lamps: 2, switches: 1, timer: { on: '07:30', off: '19:30' } },
        { id: 'c4', name: 'Bedroom upstairs', on: false, lamps: 1, switches: 1, timer: { on: '18:00', off: '23:00' } },
    ],
    nearby: [
        { key: 'a', x: -1610, y: 84, z: 1792, kind: 'lamp', label: 'Ceiling light 01', watts: 5, powered: true, distance: 2.4, circuit: 'c1' },
        { key: 'b', x: -1608, y: 84, z: 1792, kind: 'lamp', label: 'Ceiling light 01', watts: 5, powered: true, distance: 3.1, circuit: 'c1' },
        { key: 'c', x: -1607, y: 83, z: 1790, kind: 'switch', label: 'Switch', watts: 1, powered: false, distance: 4.0, circuit: 'c1' },
        { key: 'd', x: -1604, y: 83, z: 1786, kind: 'lamp', label: 'Porch light 04 brass', watts: 5, powered: false, distance: 6.8, circuit: 'c2' },
        { key: 'e', x: -1602, y: 83, z: 1785, kind: 'lamp', label: 'Industrial light, wall mounted', watts: 20, powered: true, distance: 8.1, circuit: 'c3' },
        { key: 'f', x: -1600, y: 83, z: 1784, kind: 'lamp', label: 'Spotlight', watts: 20, powered: false, distance: 9.2 },
        { key: 'g', x: -1598, y: 86, z: 1798, kind: 'switch', label: 'Switch', watts: 1, powered: false, distance: 11.0, circuit: 'c4' },
        { key: 'h', x: -1597, y: 83, z: 1780, kind: 'lamp', label: 'Ceiling light 02', watts: 5, powered: false, distance: 12.5, elsewhere: true },
    ],
    meter: { property: 'Bungalow, Bank Street 12', watts: 40, kwh: 4.42, cost: 111, day: 3.38, price: 25, arrears: 1, maxArrears: 3, cut: false },
};

// ---------- orp-railways ----------
const railShow = (tab) => ({
    action: 'show', tab, currency: '$', keys: ['F7', 'F9'],
    player: { name: 'Nadia Kowalczyk', job: 'railways', jobLabel: 'Outpost Railways', grade: 2, gradeLabel: 'Senior Driver', isEmployee: true, onDuty: true, isDispatcher: true,
        hasDriverLicense: true, hasDispatcherLicense: false, nearestTrainId: 4, nearFuelPump: true, nearRepairBay: false },
    licenses: { driver: { label: 'Train driver licence', cost: 1500 }, dispatcher: { label: 'Rail dispatcher licence', cost: 3500, minGrade: 2 } },
    prices: { shunter: 12000, minecart: 2500, maxCarts: 5, fuelPerUnit: 2, repairPerPct: 35 },
    contracts: [
        { id: 301, status: 'open', cargoLabel: 'Forged Iron', units: 400, weightKg: 4000, originLabel: 'Diersville Central', destinationLabel: 'Gravestowne Freight Yard', distance: 2350, issuer: 'Navezgane Steelworks', pay: 1850 },
        { id: 302, status: 'open', cargoLabel: 'Canned Food', units: 120, weightKg: 360, originLabel: 'North Station', destinationLabel: 'South Motel Halt', distance: 3780, issuer: 'Outpost Trading Post', pay: 1320 },
        { id: 303, status: 'open', cargoLabel: 'Concrete Mix', units: 800, weightKg: 9600, originLabel: 'Crossroads Quarry Siding', destinationLabel: 'Diersville Central', distance: 1640, issuer: 'City Construction Department', pay: 2400 },
        { id: 304, status: 'open', cargoLabel: 'Fuel Barrels', units: 40, weightKg: 1600, originLabel: 'Gravestowne Freight Yard', destinationLabel: 'Navezgane Municipal Power Plant', distance: 2900, issuer: 'City Power', pay: 2100 },
        { id: 305, status: 'claimed', cargoLabel: 'Medical Supplies', units: 30, weightKg: 90, originLabel: 'Diersville Central', destinationLabel: 'Hospital Siding', distance: 900, issuer: 'Diersville Hospital', pay: 700 },
    ],
    activeContract: { id: 305, cargoLabel: 'Medical Supplies', units: 30, originLabel: 'Diersville Central', destinationLabel: 'Hospital Siding', trainId: 4, pay: 700 },
    activeRoute: null,
    routes: [
        { id: 'loop_south', label: 'Southern Loop Passenger Service', stations: ['Diersville Central', 'South Motel Halt', 'Crossroads Quarry Siding', 'Diersville Central'], basePay: 1600, onTimeBonusPercent: 25 },
        { id: 'north_express', label: 'North Express', stations: ['Diersville Central', 'North Station', 'Gravestowne Freight Yard'], basePay: 1250, onTimeBonusPercent: 30 },
        { id: 'industrial', label: 'Industrial Shuttle', stations: ['Crossroads Quarry Siding', 'Navezgane Municipal Power Plant'], basePay: 800, onTimeBonusPercent: 20 },
    ],
    depots: [
        { id: 'depot_central', label: 'Diersville Central Engine Shed', slots: 6, usedSlots: 4, rentPrice: 1200, rentHours: 24, buyPrice: 25000, mySlot: { index: 2, mode: 'rent', expiresAt: now + 18 * 3600 } },
        { id: 'depot_north', label: 'North Station Depot', slots: 4, usedSlots: 1, rentPrice: 900, rentHours: 24, buyPrice: 18000 },
        { id: 'depot_yard', label: 'Gravestowne Freight Yard Sheds', slots: 8, usedSlots: 8, rentPrice: 1500, rentHours: 48, buyPrice: 32000 },
    ],
    fleet: [
        { id: 1, depotId: 'depot_central', label: 'Rusty Rosie', carts: 3, fuel: 640, maxFuel: 1000, condition: 82, spawnedTrainId: 4 },
        { id: 2, depotId: 'depot_central', label: 'The Midnight Coal Runner', carts: 1, fuel: 120, maxFuel: 1000, condition: 31 },
    ],
    trains: [
        { id: 4, speedKmh: 38, cars: 4, fuel: 640, maxFuel: 1000, condition: 82, derailed: false, driver: 'Nadia Kowalczyk', x: -412, z: 1655 },
        { id: 6, speedKmh: 0, cars: 2, fuel: 980, maxFuel: 1000, condition: 100, derailed: false, driver: 'Bartholomew Okonkwo-Reyes', x: 905, z: -1840 },
        { id: 9, speedKmh: 0, cars: 6, fuel: 40, maxFuel: 1000, condition: 12, derailed: true, x: 120, z: 410 },
    ],
    switches: [
        { id: 1201, name: 'Central Yard Points A', branch: 1, branches: 2, x: -380, z: 1702 },
        { id: 1202, name: 'Central Yard Points B', branch: 2, branches: 3, x: -366, z: 1714 },
        { id: 1340, name: 'Quarry Siding Junction', branch: 1, branches: 2, x: 98, z: 402 },
    ],
    barriers: [
        { key: 'b1', name: 'Bank Street Level Crossing', closed: true, state: 'closed' },
        { key: 'b2', name: 'Highway 7 Crossing (South)', closed: false, state: 'open' },
        { key: 'b3', name: 'Farm Track Crossing', closed: false, state: 'opening' },
    ],
});

// ---------- orp-weather ----------
const weatherConfig = { action: 'config', anchor: 'compass', offsetX: 0, offsetY: 0, unit: 'C', wind: 'm/s', shelter: true, events: true };

module.exports = [
    // orp-admin
    { name: 'admin-creative', resource: 'orp-admin', steps: [scene, adminCatalog, { post: adminOpen('creative'), wait: 600 }] },
    { name: 'admin-players', resource: 'orp-admin', steps: [scene, adminCatalog, { post: adminOpen('players') }] },
    { name: 'admin-reports', resource: 'orp-admin', steps: [scene, adminCatalog, { post: adminOpen('creative'), wait: 400 }, click('#tabBtnReports')] },
    { name: 'admin-tools', resource: 'orp-admin', steps: [scene, adminCatalog, { post: adminOpen('tools') }, { post: { action: 'toast', ok: true, message: 'Weather set to storm for the whole server.' } }] },
    { name: 'admin-ban', resource: 'orp-admin', steps: [scene, adminCatalog, { post: adminOpen('players') },
        { eval: "[...document.querySelectorAll('#playersList button')].filter((b) => b.textContent.trim() === 'Ban')[0].click()", wait: 250 }] },

    // orp-casino
    ...['lobby', 'blackjack', 'roulette', 'slots', 'poker', 'craps', 'vault'].map((tab) => ({
        name: `casino-${tab}`, resource: 'orp-casino',
        steps: [scene, { post: casinoOpen(tab) },
            ...(tab === 'roulette' ? [{ eval: "for (const i of [6, 19, 23, 31]) document.querySelectorAll('.roul-cell')[i].click()" }] : [])],
    })),
    { name: 'casino-cashier', resource: 'orp-casino', steps: [scene, { post: casinoOpen('lobby') }, click('#cashierBtn')] },

    // orp-chat
    { name: 'chat-feed', resource: 'orp-chat', steps: [scene, { post: chatConfig }, ...chatLines.map((l) => ({ post: { action: 'line', ...l }, wait: 40 }))] },
    { name: 'chat-typing', resource: 'orp-chat', steps: [scene, { post: chatConfig }, ...chatLines.map((l) => ({ post: { action: 'line', ...l }, wait: 40 })), { post: { action: 'open' } },
        { eval: "document.getElementById('input').value = '/me leans against the counter and waits for the clerk'" }] },

    // orp-electrician
    { name: 'electrician-grid', resource: 'orp-electrician', steps: [scene, { post: elecShow('grid') }] },
    { name: 'electrician-faults', resource: 'orp-electrician', steps: [scene, { post: elecShow('faults') }] },
    { name: 'electrician-workshop', resource: 'orp-electrician', steps: [scene, { post: elecShow('workshop') }, { post: { action: 'craftProgress', label: 'Wire Tool', ms: 60000 } }] },
    { name: 'electrician-customers', resource: 'orp-electrician', steps: [scene, { post: elecShow('customers') }] },

    // orp-hud
    { name: 'hud-full', resource: 'orp-hud', steps: [scene, { post: hudConfig }, { post: { action: 'show' } },
        { post: { action: 'hud', job: 'Police', grade: 'Chief of Police', duty: true, cash: 1240, bank: 48210, black: 3500 } },
        { post: hudStats }, { post: hudLocation }, { post: hudConditions }, { post: { action: 'money', account: 'cash', delta: -60, balance: 1180 } }, { post: { action: 'money', account: 'bank', delta: 1250, balance: 49460 } }] },

    // orp-identity
    { name: 'identity-select', resource: 'orp-identity', steps: [scene, { post: identityOpen() }] },
    { name: 'identity-creator', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill] },
    { name: 'identity-appearance', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill, ...next(1)] },
    { name: 'identity-body', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill, ...next(2)] },
    { name: 'identity-clothing', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill, ...next(3)] },
    { name: 'identity-kit', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill, ...next(4), click('.kit[data-kit="medic"]')] },
    { name: 'identity-review', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot.empty'), identityFill, ...next(4), click('.kit[data-kit="medic"]'), ...next(1)] },
    { name: 'identity-delete', resource: 'orp-identity', steps: [scene, { post: identityOpen() }, click('.slot[data-slot="2"] .slot-delete'),
        { eval: "const i = document.getElementById('modal-input'); i.value = 'Bartholomew Okonkwo-Reyes'; i.dispatchEvent(new Event('input'))" }] },

    // orp-minimap
    { name: 'minimap-hud', resource: 'orp-minimap', steps: [scene,
        { post: { action: 'config', width: 25, height: 20, offsetX: 0, offsetY: 0, followConditions: true, rotate: true, blips: true, waypoint: true, zoom: 1 } },
        { post: { action: 'conditions', count: 3 } }, { post: { action: 'show' } },
        { post: { action: 'blips', blips: [{ x: cx + 10, z: cz - 12, color: [0.24, 0.52, 0.85] }, { x: cx - 16, z: cz + 14, color: [0.88, 0.7, 0.23] }] } },
        { post: { action: 'waypoint', waypoint: { x: cx + 300, z: cz + 120 } } },
        { post: { action: 'tick', x: cx + 0.4, z: cz + 0.6, heading: 300, voxels } }] },

    // orp-notify
    { name: 'notify-toasts', resource: 'orp-notify', steps: [scene, { post: notifyConfig },
        { post: { action: 'notify', text: 'Type /character to open the character screen again.', type: 'info', seconds: 30 } },
        { post: { action: 'notify', text: 'Your Medic starter kit is in your backpack and $75 cash.', type: 'success', seconds: 30 } },
        { post: { action: 'notify', title: 'City Power', text: 'Infection (stage 2): you lose health. Helps: [e0b23a]Antibiotics[-], Herbal Antibiotics.', type: 'error', seconds: 30 } },
        { post: { action: 'notify', title: 'Outpost Railways', text: 'Freight contract #301 accepted: Forged Iron x400 from Diersville Central to Gravestowne Freight Yard.', type: 'success', seconds: 30 } }] },
    { name: 'notify-prompt', resource: 'orp-notify', steps: [scene, { post: notifyConfig },
        { post: { action: 'prompt', id: 'casino_cashier', text: 'Hold {key} to open the Outpost Grand Casino cashier', holdMs: 1500 } },
        { post: { action: 'promptHold', id: 'casino_cashier', holding: true }, wait: 700 }] },

    // orp-power
    { name: 'power-panel', resource: 'orp-power', steps: [scene, { post: powerShow }] },

    // orp-railways
    { name: 'railways-contracts', resource: 'orp-railways', steps: [scene, { post: railShow('contracts') }] },
    { name: 'railways-depot', resource: 'orp-railways', steps: [scene, { post: railShow('depot') }] },
    { name: 'railways-licences', resource: 'orp-railways', steps: [scene, { post: railShow('licences') }] },
    { name: 'railways-dispatch', resource: 'orp-railways', steps: [scene, { post: railShow('dispatch') }] },

    // orp-weather
    { name: 'weather-line', resource: 'orp-weather', steps: [scene, { post: weatherConfig }, { post: { action: 'show' } },
        { post: { action: 'weather', precip: 'storm', fog: 0.3, cloud: 0.85, temp: 61, wind: 14.6, windDir: 225, sheltered: false, phenomena: { rainbow: true }, event: { kind: 'blizzard_front', left: 340 } } }] },
];
