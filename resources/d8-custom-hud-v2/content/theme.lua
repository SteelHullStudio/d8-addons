-- d8-custom-hud-v2 content script: applies V2 Theme & Colors to vanilla 7 Days to Die menus
-- and (when Mode == 'vanilla') to vanilla HUD bars and compass.

local cfg = D8CustomHudV2.ResolveConfig(Config, true)

if cfg.skipWhenOtherHudRuns and type(ResourceStarted) == 'function' then
    for i = 1, #cfg.otherHudResources do
        local other = cfg.otherHudResources[i]
        if ResourceStarted(other) then
            print('[d8-custom-hud-v2] ' .. other .. ' is running on this server: skipping XUi theme patches. Only run one HUD version (v1, v2, v3 or v4) at a time.')
            return
        end
    end
end

local pal = cfg.palette
local rgba = D8CustomHudV2.ToRgbaString
local mix = D8CustomHudV2.MixColor

if cfg.themeMenus then
    local styles = 'XUi_Common/styles.xml'
    local selected = rgba(pal.accentBright, 255)
    local hover = rgba(mix(pal.accentBright, '#ffffff', 0.25), 255)
    local border = rgba(pal.border, 255)

    PatchXml(styles, 'set', "/styles/global/style_entry[@name='selectedColor']/@value", selected)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='hoverColor']/@value", hover)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='beige']/@value", selected)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='tan']/@value", rgba(pal.accent, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='borderColor']/@value", border)
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='darkestGrey']/@value", rgba(pal.panel, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='darkGrey']/@value", rgba(pal.panelAlt, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='mediumGrey']/@value", rgba(mix(pal.panelAlt, pal.accentDim, 0.35), 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='lightGrey']/@value", rgba(mix(pal.panelAlt, pal.border, 0.55), 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='labelColor']/@value", rgba(pal.text, 255))
    PatchXml(styles, 'set', "/styles/global/style_entry[@name='iconColor']/@value", rgba(pal.text, 255))

    local ar, ag, ab = D8CustomHudV2.ParseColor(pal.accent)
    local mr, mg, mb = D8CustomHudV2.ParseColor(mix(pal.panelAlt, pal.accentDim, 0.45))
    local br, bg, bb = D8CustomHudV2.ParseColor(pal.border)
    PatchXml(styles, 'set', "/styles/style[@name='listentry.background']/style_entry[@name='color']/@value",
        string.format("{%% !hasentry ? color(0,0,0,0) : (isselected ? color(%d, %d, %d, 170) : (hovered ? color(%d, %d, %d, 215) : color(0,0,0,0) ) ) }", ar, ag, ab, mr, mg, mb))
    PatchXml(styles, 'set', "/styles/style[@name='listentry.border']/style_entry[@name='color']/@value",
        string.format("{%% !hasentry ? color(0,0,0,0) : (isselected ? color(%d, %d, %d, 255) : (hovered ? color(255,255,255,255) : color(%d, %d, %d, 255) ) ) }", ar, ag, ab, br, bg, bb))

    PatchXml(styles, 'set', "/styles/style[@name='paging.window.background']/style_entry[@name='color']/@value", rgba(pal.panelAlt, 240))
    PatchXml(styles, 'set', "/styles/style[@name='nonpaging.window.background']/style_entry[@name='color']/@value", rgba(pal.panelAlt, 240))
    PatchXml(styles, 'set', "/styles/style[@name='paging.window.background.border']/style_entry[@name='color']/@value", border)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='select_color']/@value", selected)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='highlight_color']/@value", hover)
    PatchXml(styles, 'set', "/styles/style[@name='itemStack']/style_entry[@name='background_color']/@value", rgba(pal.panelAlt, 230))
end

if cfg.mode == 'vanilla' then
    local win = 'XUi_InGame/windows.xml'
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Health']/sprite[@name='BarContent']/@color", rgba(pal.health, 200))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Stamina']/sprite[@name='BarContent']/@color", rgba(pal.stamina, 200))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Food']/sprite[@name='BarContent']/@color", rgba(pal.food, 200))
    PatchXml(win, 'set', "/windows/window[@name='HUDLeftStatBars']//rect[@stat_type='Water']/sprite[@name='BarContent']/@color", rgba(pal.water, 200))
    PatchXml(win, 'set', "/windows/window[@name='windowCompass']/sprite[@depth='0']/@color", rgba(pal.border, 220))
    PatchXml(win, 'set', "/windows/window[@name='windowCompass']/sprite[@depth='1']/@color", rgba(pal.panel, 225))
end
