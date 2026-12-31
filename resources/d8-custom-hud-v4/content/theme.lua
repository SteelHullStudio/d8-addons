-- d8-custom-hud-v4 content script: themes vanilla 7 Days to Die XUi menus and item quality tiers.

local cfg = D8CustomHudV4.ResolveConfig(Config, true)

if cfg.skipWhenOtherHudRuns and type(ResourceStarted) == 'function' then
    for i = 1, #cfg.otherHudResources do
        local other = cfg.otherHudResources[i]
        if ResourceStarted(other) then
            print('[d8-custom-hud-v4] ' .. other .. ' is running on this server: skipping XUi theme patches. Only run one HUD version (v1, v2, v3 or v4) at a time.')
            return
        end
    end
end

local pal = cfg.palette
local rgba = D8CustomHudV4.ToRgbaString
local mix = D8CustomHudV4.MixColor

if cfg.themeMenus then
    local styles = 'XUi_Common/styles.xml'
    local selected = rgba(pal.accentBright, 255)
    local hover = rgba(mix(pal.accentBright, '#ffffff', 0.25), 255)
    local border = rgba(pal.border, 255)
    local darkest = rgba(pal.panel, 255)
    local dark = rgba(pal.panelAlt, 255)
    local medium = rgba(mix(pal.panelAlt, pal.accentDim, 0.32), 255)
    local light = rgba(mix(pal.panelAlt, pal.border, 0.52), 255)

    PatchXml(styles, 'set', "/styles/global/style_entry[@name='selectedColor']/@value", selected)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='hoverColor']/@value", hover)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='beige']/@value", selected)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='tan']/@value", rgba(pal.accent, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='borderColor']/@value", border)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='darkestGrey']/@value", darkest)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='darkGrey']/@value", dark)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='mediumGrey']/@value", medium)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='lightGrey']/@value", light)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='labelColor']/@value", rgba(pal.text, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='iconColor']/@value", rgba(pal.text, 255))

    local ar, ag, ab = D8CustomHudV4.ParseColor(pal.accent)
    local mr, mg, mb = D8CustomHudV4.ParseColor(mix(pal.panelAlt, pal.accentDim, 0.45))
    local br, bg, bb = D8CustomHudV4.ParseColor(pal.border)
    local listBg = string.format(
        "{%% !hasentry ? color(0,0,0,0) : (isselected ? color(%d, %d, %d, 175) : (hovered ? color(%d, %d, %d, 220) : color(0,0,0,0) ) ) }",
        ar, ag, ab, mr, mg, mb
    )
    local listBorder = string.format(
        "{%% !hasentry ? color(0,0,0,0) : (isselected ? color(%d, %d, %d, 255) : (hovered ? color(255,255,255,255) : color(%d, %d, %d, 255) ) ) }",
        ar, ag, ab, br, bg, bb
    )
    PatchXml(styles, 'set', "/styles/style[@name='listentry.background']/style_entry[@name='color']/@value", listBg)
    PatchXml(styles, 'set', "/styles/style[@name='listentry.border']/style_entry[@name='color']/@value", listBorder)
    PatchXml(styles, 'set', "/styles/style[@name='paging.window.background']/style_entry[@name='color']/@value", rgba(pal.panelAlt, 244))
    PatchXml(styles, 'set', "/styles/style[@name='nonpaging.window.background']/style_entry[@name='color']/@value", rgba(pal.panelAlt, 244))
    PatchXml(styles, 'set', "/styles/style[@name='paging.window.background.border']/style_entry[@name='color']/@value", border)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='select_color']/@value", selected)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='highlight_color']/@value", hover)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='background_color']/@value", rgba(pal.panelAlt, 235))
end

if cfg.themeQualityColors and type(cfg.qualityColors) == 'table' then
    for tier = 0, 6 do
        local bare = D8CustomHudV4.ToBareHex(cfg.qualityColors[tier])
        if bare then
            PatchXml('qualityinfo.xml', 'set', "/qualityinfo/quality[@key='" .. tostring(tier) .. "']/@color", bare)
        end
    end
end

if cfg.mode == 'vanilla' then
    local win = 'XUi_InGame/windows.xml'
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Health']/sprite[@name='BarContent']/@color", rgba(pal.health, 210))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Stamina']/sprite[@name='BarContent']/@color", rgba(pal.stamina, 210))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Food']/sprite[@name='BarContent']/@color", rgba(pal.food, 210))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Water']/sprite[@name='BarContent']/@color", rgba(pal.water, 210))
    PatchXml(win, 'set', "/windows/window[@name='windowCompass']/sprite[@depth='0']/@color", rgba(pal.border, 220))
    PatchXml(win, 'set', "/windows/window[@name='windowCompass']/sprite[@depth='1']/@color", rgba(pal.panel, 225))
end
