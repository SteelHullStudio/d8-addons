-- d8-weight content: the two encumbrance buffs, built from the game's own passive effects.
-- The numbers come from Config.Tiers, so a server owner tunes them in config.lua.

local tiers = (Config and Config.Tiers) or {}
local icon = (Config and Config.BuffIcon) or 'ui_game_symbol_pack_mule'

local function n(v, default)
    v = tonumber(v)
    if v == nil then return default end
    return v
end

local function effects(t)
    local list = { 'effect_group' }
    local function add(name, value)
        if value ~= 0 then
            list[#list + 1] = { 'passive_effect', name = name, operation = 'perc_add', value = value }
        end
    end
    add('WalkSpeed', n(t.Walk, 0))
    add('RunSpeed', n(t.Run, 0))
    add('CrouchSpeed', n(t.Walk, 0))
    add('JumpStrength', n(t.Jump, 0))
    add('StaminaLoss', n(t.StaminaUse, 0))
    add('StaminaChangeOT', n(t.StaminaRegen, 0))
    return list
end

local function buff(name, t, color)
    PatchXml('buffs.xml', 'append', '/buffs', { 'buff', name = name, name_key = name, description_key = name .. 'Desc',
        icon = icon, icon_color = color, remove_on_death = 'true',
        { 'stack_type', value = 'replace' },
        { 'duration', value = 0 },
        effects(t),
    })
end

if type(tiers.Heavy) == 'table' then
    buff('buffD8WeightHeavy', tiers.Heavy, '227,170,26')
end
if type(tiers.Overloaded) == 'table' then
    buff('buffD8WeightOverloaded', tiers.Overloaded, '227,86,26')
end

Text('buffD8WeightHeavy', { en = 'Heavy load', nl = 'Zware last', de = 'Schwere Last' })
Text('buffD8WeightHeavyDesc', {
    en = 'You carry a lot: you walk and run slower and tire faster.',
    nl = 'Je draagt veel: je loopt en rent langzamer en raakt sneller moe.',
    de = 'Du trägst viel: Du gehst und rennst langsamer und ermüdest schneller.',
})
Text('buffD8WeightOverloaded', { en = 'Overloaded', nl = 'Overbelast', de = 'Überladen' })
Text('buffD8WeightOverloadedDesc', {
    en = 'You carry more than you can: you barely run and your stamina drains fast. Drop something.',
    nl = 'Je draagt meer dan je kunt: je kunt amper rennen en je uithoudingsvermogen loopt snel leeg. Laat iets vallen.',
    de = 'Du trägst mehr, als du kannst: Du kannst kaum rennen und deine Ausdauer schwindet schnell. Lass etwas fallen.',
})
