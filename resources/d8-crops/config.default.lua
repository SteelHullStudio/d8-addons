-- d8-crops default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Maximum raycast distance (meters) to inspect a crop block.
    MaxDistance = 4.5,

    -- How often (milliseconds) the client checks the aimed block.
    PollIntervalMs = 450,

    -- Show the DAY8 Minimal Dark NUI tooltip when looking at a crop.
    EnableHudTooltip = true,

    -- Also set a per-player world block label using SetBlockInfo on the server.
    EnableWorldBlockInfo = false,

    -- Show crops that are already fully grown ("Ready to harvest").
    ShowMatureCrops = true,
}
