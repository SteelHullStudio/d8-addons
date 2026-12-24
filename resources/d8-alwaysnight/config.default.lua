-- d8-alwaysnight settings. Copy this file to config.lua to change it; anything left out keeps the value here.
Config = {}

-- On when the resource starts. /alwaysnight off (or the Enable export) switches it off and that is remembered.
Config.Enabled = true

-- Zombies move, sense and spawn as at night all day, and the sun and moon stay at midnight (Day8Core 0.7.241 and
-- later; on an older core only the darkness below works and the server log says so). false: only the darkness.
Config.HoldNight = true

-- How dark: one of the names in Config.Darkness.
Config.Level = 'night'

-- The darkness levels. Each is sent to every player's sky as it is: fogDensity 0..1, fogHeight in metres,
-- fogColor { r, g, b } 0..1, cloudCoverage 0..1 (false leaves the weather's clouds alone). With d8-weather on, its
-- fog and clouds win while it sets them (a storm, horde fog); when it lets them go this darkness is back.
Config.Darkness = {
    dusk  = { fogDensity = 0.12, fogHeight = 120, fogColor = { 0.32, 0.26, 0.36 }, cloudCoverage = false },
    night = { fogDensity = 0.22, fogHeight = 90,  fogColor = { 0.06, 0.07, 0.10 }, cloudCoverage = false },
    black = { fogDensity = 0.45, fogHeight = 60,  fogColor = { 0.00, 0.00, 0.00 }, cloudCoverage = 1.0 },
}

-- d8-sleep: there is no morning to sleep towards, so it says there is nothing to skip.
Config.BlockSleep = true
Config.SleepResource = 'd8-sleep'

-- Admin command (false: none) and the ace it needs. /alwaysnight on | off | <level>
Config.Command = 'alwaysnight'
Config.Ace = 'd8alwaysnight.admin'

Config.Texts = {
    NoSkip = 'the sun does not come back here, there is nothing to skip',
    On = 'The night does not end any more ({level}).',
    Off = 'The sun comes back.',
    Level = 'Darkness: {level}.',
    Usage = 'Use: /{command} on | off | {levels}',
    NoAce = 'You may not change the night.',
    UnknownLevel = 'No darkness called {level}.',
    OldCore = 'd8-alwaysnight: this Day8Core cannot hold the night (0.7.241 and later can): only the darkness is shown, zombies still follow the clock.',
}
