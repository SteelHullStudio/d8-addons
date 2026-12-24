-- d8-custom-models settings.
-- Day8 copies this file to config.lua on first start: edit config.lua, not this file.
-- Drop any .fbx, .glb or .obj file into models/, add it to files {} in resource.lua,
-- then reference it below or spawn it with /spawnmodel.

Config = {
    -- Whether only admins can run /spawnmodel (false = any player on the server can put models in the world).
    AdminOnlySpawn = true,

    -- The largest size a player can give what they wear with /modelscale.
    MaxScale = 2,

    -- Attachable model presets (/equipmodel <name> or /equipmodel clear).
    -- Each preset can contain one or more slots attached to player bones.
    -- Common 7DTD player bones: Head, Neck, Spine1, Spine2, Hips, LeftShoulder, RightShoulder,
    -- LeftArm, RightArm, LeftForeArm, RightForeArm, LeftHand, RightHand, LeftUpLeg, RightUpLeg.
    Presets = {
        helm = {
            {
                slot = 'head',
                model = 'models/knight_helm.fbx',
                bone = 'Head',
                offset = { x = 0.0, y = 0.06, z = 0.01 },
                rotation = { x = 0.0, y = 0.0, z = 0.0 },
                scale = { x = 1.0, y = 1.0, z = 1.0 },
                materials = {
                    Steel = { color = '#aeb6c0', metallic = 0.85, smoothness = 0.65 },
                    Brass = { color = '#d4aa48', metallic = 0.90, smoothness = 0.72 },
                },
            },
        },
        pauldron_l = {
            {
                slot = 'left_shoulder',
                model = 'models/knight_pauldron.obj',
                bone = 'LeftShoulder',
                offset = { x = -0.05, y = 0.04, z = 0.0 },
                rotation = { x = 0.0, y = 0.0, z = 18.0 },
                scale = 1.0,
            },
        },
        pauldron_r = {
            {
                slot = 'right_shoulder',
                model = 'models/knight_pauldron.obj',
                bone = 'RightShoulder',
                offset = { x = 0.05, y = 0.04, z = 0.0 },
                rotation = { x = 0.0, y = 180.0, z = -18.0 },
                scale = 1.0,
            },
        },
        knight = {
            {
                slot = 'head',
                model = 'models/knight_helm.fbx',
                bone = 'Head',
                offset = { x = 0.0, y = 0.06, z = 0.01 },
                rotation = { x = 0.0, y = 0.0, z = 0.0 },
                scale = 1.0,
                materials = {
                    Steel = { color = '#aeb6c0', metallic = 0.85, smoothness = 0.65 },
                    Brass = { color = '#d4aa48', metallic = 0.90, smoothness = 0.72 },
                },
            },
            {
                slot = 'left_shoulder',
                model = 'models/knight_pauldron.obj',
                bone = 'LeftShoulder',
                offset = { x = -0.05, y = 0.04, z = 0.0 },
                rotation = { x = 0.0, y = 0.0, z = 18.0 },
                scale = 1.0,
            },
            {
                slot = 'right_shoulder',
                model = 'models/knight_pauldron.obj',
                bone = 'RightShoulder',
                offset = { x = 0.05, y = 0.04, z = 0.0 },
                rotation = { x = 0.0, y = 180.0, z = -18.0 },
                scale = 1.0,
            },
        },
    },

    -- Maximum spawned world props kept per player via /spawnmodel.
    MaxPropsPerPlayer = 10,
}
