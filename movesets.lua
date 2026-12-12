if not _G.charSelectExists then return end

ACT_JERNADO = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR)
ACT_DASH = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_ALLOW_VERTICAL_WIND_ACTION)
ACT_BOOST = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_ALLOW_VERTICAL_WIND_ACTION)
ACT_TRICK = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_ALLOW_VERTICAL_WIND_ACTION)
ACT_BREAK_DOWN = allocate_mario_action(ACT_GROUP_MOVING | ACT_FLAG_MOVING | ACT_FLAG_ATTACKING)
ACT_RAIL_GRIND = allocate_mario_action(ACT_GROUP_MOVING | ACT_FLAG_MOVING | ACT_FLAG_INTANGIBLE)
ACT_FORCE_STOMP = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_INTANGIBLE)
ACT_SCREW_SPIN = allocate_mario_action(ACT_GROUP_MOVING | ACT_FLAG_MOVING) -- | ACT_FLAG_INTANGIBLE)
ACT_POLE_GRIND = allocate_mario_action(ACT_GROUP_AUTOMATIC | ACT_FLAG_ON_POLE)-- | ACT_FLAG_INTANGIBLE)
ACT_EVILSWAG_SHELL_RIDE = allocate_mario_action(ACT_GROUP_MOVING | ACT_FLAG_MOVING | ACT_FLAG_RIDING_SHELL)
ACT_EVILSWAG_SHELL_JUMP = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_CONTROL_JUMP_HEIGHT | ACT_FLAG_RIDING_SHELL)
ACT_HORT = allocate_mario_action(ACT_GROUP_AIRBORNE | ACT_FLAG_AIR | ACT_FLAG_CONTROL_JUMP_HEIGHT | ACT_FLAG_RIDING_SHELL | ACT_FLAG_INVULNERABLE)

fuelMax = 0
local ANGLE_QUEUE_SIZE = 9
local SPIN_TIMER_SUCCESSFUL_INPUT = 4
local fuelMaxInc = 100
local fuelCost = 25
local comboTimerMax = 35
local comboOpacityMax = 10
local railGrindRange = 0x2000
local minTrickHeight = 250
local turn90 = degrees_to_sm64(90)
local loaded = false
local betterCoins = false
local id_bhvMasterCapBox = get_id_from_behavior_name("bhvMasterCapBox")
local shellHudTimerMax = 70
local ARG_SHELL_JUMP = 0
local ARG_SHELL_BUMP = 255

gJerStates = {}
for i = 0, MAX_PLAYERS - 1 do
    gPlayerSyncTable[i].hortActive = 0
    gPlayerSyncTable[i].jerHatState = 0
    gJerStates[i] = {
        --index = network_global_index_from_local(0),
        canJernado = true,
        canDash = true,
        canBoost = true,
        perfectTimer = 0,
        fuel = 0,
        fuelLerp = 0,
        boostSpeed = 0,
        prevPosY = 0,
        prevAngle = 0,
        prevVel = 0,
        combo = 0,
        comboTimer = 0,
        comboOpacity = 0,
        comboPhrase = "",
        comboPhraseScale = 0,
        needleAngle = 0,
        score = 0,
        trickName = "",
        railDir = 0,
        railTrick = -1,
        screwSpeed = 0,
        shellAngle = 0,
        driftTimer = 0,
        shellBoost = 0,
        hasShell = mod_storage_load_bool("hasShell"),
        shellHudTimer = shellHudTimerMax,
        shellHudPos = 0,
        highscore = mod_storage_load_integer("highscore"),
        highscoreScale = 0,
        gfxX = 0,
        gfxY = 0,
        gfxZ = 0,
        shellX = 0,
        shellZ = 0,
        hort = {
            speed = 0,
            steer = 0,
            fakeYaw = 0,
            realYaw = 0,
            slowpokes = 0,
            cameraYaw = 0,
        },
        -- spin
        stickLastAngle = 0,
        spinDirection = 0,
        spinBufferTimer = 0,
        spinInput = 0,
        lastStickMag = 0,
        angleDeltaQueue = {},
        -- cool shit
        isKirby = false,
    }
    for j=0,(ANGLE_QUEUE_SIZE-1) do gJerStates[i].angleDeltaQueue[j] = 0 end
end

function mario_update_spin_input(m) -- taken from extended moveset
    local e = gJerStates[m.playerIndex]
    local rawAngle = atan2s(-m.controller.stickY, m.controller.stickX)
    e.spinInput = 0

    -- prevent issues due to the frame going out of the dead zone registering the last angle as 0
    if e.lastStickMag > 60 and m.controller.stickMag > 60 then
        local angleOverFrames = 0
        local thisFrameDelta = 0
        local i = 0

        local newDirection = e.spinDirection
        local signedOverflow = 0

        if rawAngle < e.stickLastAngle then
            if e.stickLastAngle - rawAngle > 0x8000 then
                signedOverflow = 1
            end
            if signedOverflow ~= 0 then
                newDirection = 1
            else
                newDirection = -1
            end
        elseif rawAngle > e.stickLastAngle then
            if rawAngle - e.stickLastAngle > 0x8000 then
                signedOverflow = 1
            end
            if signedOverflow ~= 0 then
                newDirection = -1
            else
                newDirection = 1
            end
        end

        if e.spinDirection ~= newDirection then
            for i=0,(ANGLE_QUEUE_SIZE-1) do
                e.angleDeltaQueue[i] = 0
            end
            e.spinDirection = newDirection
        else
            for i=(ANGLE_QUEUE_SIZE-1),1,-1 do
                e.angleDeltaQueue[i] = e.angleDeltaQueue[i-1]
                angleOverFrames = angleOverFrames + e.angleDeltaQueue[i]
            end
        end

        if e.spinDirection < 0 then
            if signedOverflow ~= 0 then
                thisFrameDelta = math.floor((1.0*e.stickLastAngle + 0x10000) - rawAngle)
            else
                thisFrameDelta = e.stickLastAngle - rawAngle
            end
        elseif e.spinDirection > 0 then
            if signedOverflow ~= 0 then
                thisFrameDelta = math.floor(1.0*rawAngle + 0x10000 - e.stickLastAngle)
            else
                thisFrameDelta = rawAngle - e.stickLastAngle
            end
        end

        e.angleDeltaQueue[0] = thisFrameDelta
        angleOverFrames = angleOverFrames + thisFrameDelta

        if angleOverFrames >= 0xA000 then
            e.spinBufferTimer = SPIN_TIMER_SUCCESSFUL_INPUT
        end


        -- allow a buffer after a successful input so that you can switch directions
        if e.spinBufferTimer > 0 then
            e.spinInput = 1
            e.spinBufferTimer = e.spinBufferTimer - 1
        end
    else
        e.spinDirection = 0
        e.spinBufferTimer = 0
    end

    e.stickLastAngle = rawAngle
    e.lastStickMag = m.controller.stickMag
end

local trickPoints = {
    ["trick"]       = 1,
    ["firstie"]     = 5,
    ["speedkick"]   = 10,
    ["sledgekick"]  = 15,
    ["breakdown"]   = 2,
    ["grind"]       = 1,
    ["forcestomp"]  = 10,
    ["screw"]       = 1,
    ["pole"]        = 5,
    ["ollie"]       = 5,
}

local comboPhrases = {
    [0]  = "",
    [1]  = "",
    [2]  = "",
    [3]  = "",
    [4]  = "Subpar.",
    [5]  = "Mediocre.",
    [6]  = "Not Bad.",
    [7]  = "Dude, What?",
    [8]  = "Perchance...",
    [9]  = "Gormful!",
    [10] = "Gnarly!",
    [11] = "Pimpin!",
    [12] = "Tubular!",
    [13] = "Diggin' it!",
    [14] = "SWEET!",
    [15] = "DAYUMN!",
    [16] = "EVILSWAG!",
    [17] = "BOMB AS HELL!",
    [18] = "DANCE BABY YEAH!",
    [19] = "ALL CITY!",
    [20] = "Keep it up Baby!",
}

---@class m gMarioStates
---@class e gJerStates
---@param addcombo integer (0 or 1) whether the trick increases your combo or not.
---@param addscore integer amount of fuel to add from the trick. Multiplied by 10 for score.
---@param name string the name of the trick that will be displayed.
---@param dosound integer whether to play a sound for the trick. 0 none, 1 short, 2 BRC trick.
---@param dostars boolean whether to spawn star particles when doing the trick.
local function jerComboAdd(m, e, addcombo, addscore, name, dosound, dostars)
    local triAnimState = 0
    if e.combo < 7 then
        triAnimState = 1
    elseif e.combo < 19 then
        triAnimState = 2
    end
    if dostars then
        spawn_triangle_break_particles(7, 139, 0.2, triAnimState) 
    end
    e.combo = e.combo + addcombo
    if addcombo == 0 and e.combo == 0 then
        e.combo = 1
    elseif addcombo == 1 and (e.combo <= #comboPhrases or e.combo == 100) then
        e.comboPhraseScale = 0
    end
    e.comboTimer = comboTimerMax
    e.fuel = e.fuel + (addscore * e.combo)
    e.score = e.score + (addscore * e.combo)*10
    e.trickName = name
    if dosound == 1 and m.playerIndex == 0 then
        audio_stream_play(SOUND_JB_BAP, true, pause_check())
        audio_stream_set_frequency(SOUND_JB_BAP, (math.random(90, 120)/100))
    elseif dosound == 2 then
        audio_sample_play(SOUND_JB_TRICK, m.pos, pause_check())
    end
end

---@param state integer Hat state
local function jerSetHatState(m, state)
    local s = gPlayerSyncTable[m.playerIndex]
    if m.playerIndex == 0 then
        s.jerHatState = state
    end
end

local function jerEndHort(m)
    local e = gJerStates[m.playerIndex]
    local s = gPlayerSyncTable[m.playerIndex]
    if s.hortActive == 0 or m.playerIndex ~= 0 then return end
    s.hortActive = 0
    e.hort.slowpokes = 0
    audio_stream_stop(MUSIC_JB_HORT_LOOP)
    audio_stream_play(MUSIC_JB_HORT_END, false, pause_check())
    m.capTimer = 1
    jerSetHatState(m, JB_HAT_STATE_OFF)
end

---@param m MarioState
---@param offY integer Y offset from mario's position
---@param scale integer size of the particle
---@param yaw integer angle from 180 degrees of mario's angle
---@param velHorz integer o.oForwardVel
---@param velVert integer o.oVelY
local function jerDoBoostParticles(m, offY, scale, yaw, velHorz, velVert)
    local offHorz = m.forwardVel
    local trailX = m.pos.x + (offHorz * sins(m.faceAngle.y))
    local trailZ = m.pos.z + (offHorz * coss(m.faceAngle.y))
    spawn_non_sync_object(id_bhvShrinkParticle, E_MODEL_RED_FLAME, trailX, m.pos.y + offY, trailZ, function(o)
        o.oBehParams    = scale or 1
        o.oMoveAngleYaw = m.faceAngle.y + 0x8000 + (yaw or 0)
        o.oForwardVel   = velHorz or 0
        o.oVelY         = velVert or 0
    end)
end

------------------
-- CUSTOM MOVES --
------------------

local trickTable = {
    [0] = {name = "Ankle Grab",     anim = "jb_anim_trick_1",   hand = MARIO_HAND_FISTS,        start = 0,  fin = 20},
    [1] = {name = "Helicopter",     anim = "jb_anim_trick_2",   hand = MARIO_HAND_OPEN,         start = 12, fin = 20},
    [2] = {name = "Skate Pro",      anim = "jb_anim_trick_3",   hand = 5,                       start = 0,  fin = 20},
    [3] = {name = "Shoot 4 The Sky",anim = "jb_anim_trick_4",   hand = MARIO_HAND_PEACE_SIGN,   start = 5,  fin = 12},
}
local trickTableGrind = {
    [1] = {name = "Cartwheel",      anim = "jb_anim_trick_rail_1", hand = MARIO_HAND_FISTS,     start = 0,  fin = 20},
    [2] = {name = "ReversO",        anim = "jb_anim_trick_rail_2", hand = MARIO_HAND_OPEN,      start = 0,  fin = 20},
    [3] = {name = "Roundhouse",     anim = "jb_anim_trick_rail_3", hand = MARIO_HAND_FISTS,     start = 0,  fin = 20},
}
local trickTableShell = {
    [1] = {name = "Ollie King",     anim = "jb_anim_trick_shell_2",     hand = MARIO_HAND_RIGHT_OPEN,   marioRotY = 0x25000,    shellRotX = 0,          shellRotZ = 0},
    [2] = {name = "Pocket Change",  anim = "jb_anim_trick_shell_1",     hand = MARIO_HAND_OPEN,         marioRotY = 0,          shellRotX = 0,          shellRotZ = 0x25000},
    [3] = {name = "Early Turt",     anim = "jb_anim_trick_shell_1",     hand = MARIO_HAND_OPEN,         marioRotY = 0,          shellRotX = 0x20000,    shellRotZ = 0},
}
local trickTableHort = {
    [5]  = "Greenhorn",
    [10] = "Ranch Hand",
    [15] = "Texas Roadhouse",
    [20] = "Highwayman",
    [25] = "Crazy Shane",
    [30] = "JOYRIDE OUTLAW",
}

local function act_jernado(m)

    m.marioBodyState.eyeState = MARIO_EYES_CLOSED
    m.marioBodyState.handState = MARIO_HAND_OPEN
    smlua_anim_util_set_animation(m.marioObj, "jb_anim_jernado")

    if m.actionTimer == 1 then
        play_character_sound(m, CHAR_SOUND_YEEHAW)
    end

    local stepResult = common_air_action_step(m, ACT_FREEFALL_LAND, MARIO_ANIM_TRIPLE_JUMP, AIR_STEP_CHECK_LEDGE_GRAB)
    if stepResult == AIR_STEP_HIT_WALL then
        set_mario_action(m, ACT_AIR_HIT_WALL, 0)
    elseif stepResult == AIR_STEP_GRABBED_LEDGE then
        m.marioObj.header.gfx.animInfo.animID = -1
    end
    if m.actionTimer > 40 then
        set_mario_action(m, ACT_FREEFALL, 0)
    end
    if m.actionTimer > 0 then
        if m.actionTimer % 5 == 0 and m.actionTimer < 26 then
            play_sound(SOUND_ACTION_TWIRL, m.marioObj.header.gfx.cameraToObject)
        end
    end

    if m.actionTimer < 30 and m.action ~= ACT_FREEFALL then
        local target = 18 - (m.actionTimer * (math.abs(m.forwardVel/25)))

        m.vel.y = math.clamp(approach_s32(m.vel.y, target, 20, 0), 0, 30)
        set_mario_particle_flags(m, PARTICLE_DUST, 0)
    else
        m.vel.y = m.vel.y + 1
    end

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_JERNADO, act_jernado)

local function act_dash(m)

    m.marioBodyState.handState = MARIO_HAND_OPEN

    if m.actionTimer == 1 then
        m.faceAngle.y = m.intendedYaw
        --m.forwardVel = m.forwardVel - 5
        m.vel.y = 20
        if m.forwardVel < 0 and m.input & INPUT_NONZERO_ANALOG == 0 then
            m.forwardVel = 60
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
        elseif m.forwardVel < 40 then
            m.forwardVel = 40
        end
    end

    local stepResult = common_air_action_step(m, ACT_FREEFALL_LAND, MARIO_ANIM_RUNNING_UNUSED, AIR_STEP_CHECK_LEDGE_GRAB)
    if stepResult == AIR_STEP_HIT_WALL then
        return set_mario_action(m, ACT_AIR_HIT_WALL, 0)
    elseif stepResult == AIR_STEP_GRABBED_LEDGE then
        m.marioObj.header.gfx.animInfo.animID = -1
    end

    if m.actionTimer > 0 and m.actionTimer < 4 then
        set_anim_to_frame(m, 0)
        m.vel.y = m.vel.y + 2
    else
        if m.input & INPUT_B_PRESSED ~= 0 then
            set_mario_action(m, ACT_DIVE, 0)
        elseif m.input & INPUT_Z_PRESSED ~= 0 then
            set_mario_action(m, ACT_GROUND_POUND, 0)
        end
    end
    if m.actionTimer > 0 and m.actionTimer < 15 then
        play_sound(SOUND_AIR_BOWSER_SPIT_FIRE, m.marioObj.header.gfx.cameraToObject)
        jerDoBoostParticles(m,
            140,
            2,
            math.random(-0x1500, 0x1500),
            math.random(30, 35),
            math.random(-20, 20)
        )
        --set_mario_particle_flags(m, PARTICLE_FIRE, 0)
    end

    m.actionTimer = m.actionTimer + 1
    return smlua_anim_util_set_animation(m.marioObj, "jb_anim_boost")
end
hook_mario_action(ACT_DASH, act_dash)

local function act_boost(m)
    local e = gJerStates[m.playerIndex]
    local metalCheck = m.flags & MARIO_METAL_CAP ~= 0

    m.marioBodyState.handState = MARIO_HAND_OPEN

    if m.actionState == 0 then
        set_mario_animation(m, MARIO_ANIM_DOUBLE_JUMP_FALL)
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_boost_start")
        m.marioObj.header.gfx.angle.y = m.faceAngle.y
        if m.actionTimer >= 7 then
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            m.actionState = 2
        elseif m.input & INPUT_Z_DOWN ~= 0 and m.pos.y <= (m.floorHeight + 50) then
            m.actionTimer = -1
            m.actionState = 1
        end
    elseif m.actionState == 1 then
        set_mario_animation(m, MARIO_ANIM_DOUBLE_JUMP_FALL)
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_boost_charge")
        m.marioBodyState.handState = MARIO_HAND_FISTS
        m.pos.y = m.floorHeight + 1
        m.marioObj.header.gfx.pos.y = m.floorHeight + 1
        if m.actionTimer == 0 then
            e.boostSpeed = 0
        elseif m.actionTimer > 0 and e.boostSpeed <= 99.5 then
            e.boostSpeed = e.boostSpeed + 1
            m.forwardVel = e.boostSpeed
            if m.actionTimer % 4 == 0 then
                e.fuel = e.fuel - 1
            end
            play_sound_with_freq_scale(SOUND_AIR_BOWSER_SPIT_FIRE, m.marioObj.header.gfx.cameraToObject, e.boostSpeed/100)
            local trailX = m.pos.x + (-40 * sins(m.faceAngle.y))
            local trailZ = m.pos.z + (-40 * coss(m.faceAngle.y))
            spawn_non_sync_object(id_bhvShrinkParticle, E_MODEL_RED_FLAME, trailX, m.pos.y + 80, trailZ, function(o)
                o.oBehParams    = 2
                o.oMoveAngleYaw = m.faceAngle.y + 0x8000 + math.random(-0x2000, 0x2000)
                o.oForwardVel   = 40
                o.oVelY         = -5
            end)
        end
        if m.input & INPUT_Z_DOWN == 0 then
            play_sound_with_freq_scale(SOUND_OBJ_CANNON4, m.marioObj.header.gfx.cameraToObject, 0.5)
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            m.actionState = 2
        end
        if e.fuel <= 0 then
            m.vel.y = 35
            play_sound_with_freq_scale(SOUND_OBJ_CANNON4, m.marioObj.header.gfx.cameraToObject, 2)
            set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
            return set_mario_action(m, ACT_THROWN_FORWARD, 0)
        end
        if m.controller.buttonDown & L_TRIG == 0 or m.actionTimer > 120 then
            return set_mario_action(m, ACT_FORWARD_GROUND_KB, 0)
        end
    elseif m.actionState == 2 then
        play_sound(SOUND_AIR_BOWSER_SPIT_FIRE, m.marioObj.header.gfx.cameraToObject)
        jerDoBoostParticles(m,
                80,
                4,
                math.random(-0x1000, 0x1000),
                math.random(30, 35),
                math.random(0, 30)
            )
        --set_mario_particle_flags(m, PARTICLE_FIRE, 0)

        smlua_anim_util_set_animation(m.marioObj, "jb_anim_boost_steer")
        mario_set_forward_vel(m, e.boostSpeed)

        local dYaw = math.s16(m.faceAngle.y - m.intendedYaw)
        local max = 30
        local val04 = math.clamp((dYaw * m.forwardVel / 12), -max, max)

        e.gfxY = approach_s16_symmetric(e.gfxY, val04, 3)

        set_anim_to_frame(m, (30 + e.gfxY))

        local stepResult = common_air_action_step(m, ACT_BRAKING, MARIO_ANIM_DOUBLE_JUMP_FALL, AIR_STEP_CHECK_LEDGE_GRAB)
        if stepResult == AIR_STEP_HIT_WALL then
            if e.isKirby then
                m.forwardVel = -50
                return set_mario_action(m, ACT_FORWARD_ROLLOUT, 0)
            end
            return set_mario_action(m, ACT_AIR_HIT_WALL, 0)
        elseif stepResult == AIR_STEP_GRABBED_LEDGE then
            m.marioObj.header.gfx.animInfo.animID = -1
        end

        if e.boostSpeed < 30 then
            e.boostSpeed = 30
        elseif e.boostSpeed < 73 then
            e.boostSpeed = e.boostSpeed + 1
        end

        m.vel.y = math.clamp((m.vel.y + 3), -20, 0)
        --e.boostSpeed = math.clamp((e.boostSpeed + 1), 30, metalCheck and 100 or 73)
        m.faceAngle.y = approach_s16_symmetric(m.faceAngle.y, m.intendedYaw, 0x200)
        m.marioObj.header.gfx.pos.y = m.pos.y - 50
        m.peakHeight = m.pos.y
        e.fuel = e.fuel - 1

        if m.pos.y < (m.waterLevel + 50) then
            m.pos.y = m.waterLevel + 50
            m.vel.y = 0
            spawn_non_sync_object(id_bhvWaterSplash, E_MODEL_WATER_SPLASH, m.pos.x, m.waterLevel, m.pos.z, function(oSplash)
            end)
            spawn_non_sync_object(id_bhvWaterSplash, E_MODEL_WATER_SPLASH, m.pos.x - m.vel.x*0.5, m.waterLevel, m.pos.z - m.vel.z*0.5, function(oSplash)
            end)
        elseif m.pos.y < (m.floorHeight + 50) then
            m.pos.y = m.floorHeight + 50
            m.vel.y = 0
        end
    end

    if m.controller.buttonDown & L_TRIG == 0 or e.fuel == 0 then
        m.pos.y = m.pos.y - 50
        set_mario_action(m, ACT_FREEFALL, 0)
    end

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_BOOST, act_boost)

local function act_trick(m)
    local e = gJerStates[m.playerIndex]

    m.peakHeight = m.pos.y

    if m.actionState == 0 then
        play_character_sound(m, CHAR_SOUND_TRICK_1)
        m.marioObj.header.gfx.animInfo.animID = -1
        local name = trickTable[m.actionArg].name
        if m.prevAction & ACT_FLAG_AIR == 0 then
            name = (m.vel.y ~= 30 and "Pop " or "Short ")..name
        end
        jerComboAdd(m, e, 1, trickPoints["trick"], name, 1, true)
        m.actionState = 1
    end

    local stepResult = common_air_action_step(m, ACT_FREEFALL_LAND_STOP, CHAR_ANIM_BREAKDANCE, AIR_STEP_NONE)
    if stepResult == AIR_STEP_LANDED then
        m.actionArg = 0
        if m.input & INPUT_Z_DOWN ~= 0 then
            set_mario_action(m, ACT_SLIDE_KICK_SLIDE, 0)
        end
    end
    if m.actionTimer == 20 then
        set_mario_action(m, ACT_FREEFALL, 0)
        --m.action == ACT_FREEFALL
        --m.actionArg = 0
    end
    if m.input & INPUT_Z_PRESSED ~= 0 and m.vel.y > -70 then
        set_mario_particle_flags(m, PARTICLE_HORIZONTAL_STAR, 0)
        m.vel.y = -75
    end

    if m.vel.y < 0 then m.vel.y = m.vel.y + 1 end
    smlua_anim_util_set_animation(m.marioObj, trickTable[m.actionArg].anim)
    if m.marioObj.header.gfx.animInfo.animFrame >= trickTable[m.actionArg].start and m.marioObj.header.gfx.animInfo.animFrame <= trickTable[m.actionArg].fin then
        m.marioBodyState.handState = trickTable[m.actionArg].hand
    end

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_TRICK, act_trick, INT_KICK)

local function act_break_down(m)
    local e = gJerStates[m.playerIndex]
    local frame = m.marioObj.header.gfx.animInfo.animFrame
    local metalCheck = m.flags & MARIO_METAL_CAP ~= 0

    e.prevPosY = m.pos.y

    set_mario_animation(m, MARIO_ANIM_RUNNING_UNUSED)
    smlua_anim_util_set_animation(m.marioObj, "jb_anim_break_down")

    if m.actionTimer == 0 then
        e.boostSpeed = m.forwardVel + 10
        set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
        play_character_sound(m, CHAR_SOUND_TRICK_2)
        m.vel.y = 0
    elseif m.actionTimer == 20 then
        audio_sample_play(SOUND_JB_TRICK, m.pos, pause_check())
    end
    if frame < 30 then
        if frame == 5 or frame == 10 then
            play_sound(SOUND_GENERAL_SWISH_WATER, m.marioObj.header.gfx.cameraToObject)
        end
    end

    m.faceAngle.y = approach_s16_symmetric(m.faceAngle.y, m.intendedYaw, 500)

    if e.boostSpeed > 30 then
        set_mario_particle_flags(m, PARTICLE_DUST, 0)
    end

    mario_set_forward_vel(m, math.clamp(e.boostSpeed, 15, metalCheck and 130 or 110))
    local stepResult = perform_ground_step(m)
    if stepResult == GROUND_STEP_HIT_WALL then
        m.particleFlags = m.particleFlags | PARTICLE_VERTICAL_STAR
        m.action = ACT_BACKWARD_GROUND_KB
    elseif stepResult == GROUND_STEP_LEFT_GROUND then
        set_mario_action(m, ACT_FREEFALL, 0)
        m.vel.y = 5
    end

    e.boostSpeed = (e.boostSpeed - 0.2 + (e.prevPosY - m.pos.y)/(metalCheck and 5 or 10))
    if e.boostSpeed <= 15 then
        set_mario_action(m, ACT_BUTT_SLIDE_STOP, 0)
    end

    if m.input & INPUT_A_PRESSED ~= 0 then
        m.pos.y = m.pos.y + 5
        m.vel.y = 30
        return set_mario_action(m, ACT_TRICK, math.random(0, #trickTable))
    elseif m.input & INPUT_B_PRESSED ~= 0 then
        local velTrade = math.max(m.forwardVel - 30, 0)*0.75
        m.forwardVel = m.forwardVel - velTrade
        m.vel.y = 50 + velTrade
        m.pos.y = m.pos.y + 5
        return set_mario_action(m, ACT_TRICK, math.random(0, #trickTable))
    end

    if m.actionTimer > 29 then
        e.gfxY = e.gfxY + math.round(m.forwardVel * 0x55)
    end
    if e.gfxY > 0x10000 then
        if m.forwardVel > 35 then
            play_sound(SOUND_GENERAL_SWISH_WATER, m.marioObj.header.gfx.cameraToObject)
            jerComboAdd(m, e, 0, trickPoints["breakdown"], "Break it Down", 0, false)
        end
        e.gfxY = e.gfxY - 0x10000
    end
    m.marioObj.header.gfx.angle.y = e.gfxY

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_BREAK_DOWN, act_break_down)

local function act_rail_grind(m)
    local e = gJerStates[m.playerIndex]
    local intendedDYaw = math.s16(m.intendedYaw - m.faceAngle.y)
    local speed = m.forwardVel < 45 and 45 or m.forwardVel

    --center_free_camera()
    --center_rom_hack_camera()

    play_sound(SOUND_MOVING_TERRAIN_SLIDE + m.terrainSoundAddend, m.marioObj.header.gfx.cameraToObject)
    spawn_mist_particles_variable(1, 0, 5)
    set_mario_animation(m, MARIO_ANIM_RUNNING_UNUSED)
    m.marioBodyState.handState = MARIO_HAND_OPEN

    if m.actionState == 0 then
        if intendedDYaw > 0 then
            e.railDir = 1
        elseif intendedDYaw < 0 then
            e.railDir = -1
        end
        m.faceAngle.y = m.faceAngle.y + (turn90 * e.railDir)
        set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
        e.boostSpeed = speed
        e.gfxY = m.faceAngle.y
        m.vel.x = 0
        m.vel.y = 0
        m.vel.z = 0
        play_character_sound(m, CHAR_SOUND_HOOHOO)
        m.actionTimer = 0
        m.actionState = 1
    end

    if m.actionTimer >= 20 or m.actionArg == 0 then
        if m.actionArg == 2 then
            if (m.actionTimer % 4) == 0 then
                jerComboAdd(m, e, 0, trickPoints["grind"], "Reverse Soaps", 0, false)
            end
        else
            if (m.actionTimer % 5) == 0 then
                jerComboAdd(m, e, 0, trickPoints["grind"], "Soap Shoes", 0, false)
            end
        end
    end

    if m.input & INPUT_A_PRESSED ~= 0 and m.actionTimer > 1 then
        m.pos.y = m.pos.y + 10
        m.forwardVel = speed
        return set_mario_action(m, ACT_JUMP, 0)
    end

    if m.input & INPUT_B_PRESSED ~= 0 and ((m.actionTimer > 1 and m.actionArg == 0) or m.actionTimer >= 21) then
        m.actionArg = math.random(1, #trickTableGrind)
        play_character_sound(m, CHAR_SOUND_TRICK_1)
        set_anim_to_frame(m, 0)
        jerComboAdd(m, e, 1, trickPoints["trick"], trickTableGrind[m.actionArg].name, 1, true)
        m.actionTimer = 1
    end
    if m.actionArg == 0 then
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_shell_ride_start")
    else
        smlua_anim_util_set_animation(m.marioObj, trickTableGrind[m.actionArg].anim)
    end

    m.forwardVel = e.boostSpeed
    m.pos.y = m.floorHeight
    --m.pos.x = m.pos.x + (e.boostSpeed * sins(m.faceAngle.y))
    --m.pos.z = m.pos.z + (e.boostSpeed * coss(m.faceAngle.y))

    local ray1 = collision_find_surface_on_ray( m.pos.x + (e.boostSpeed * sins(m.faceAngle.y)) + (50 * sins(m.faceAngle.y + (turn90 * e.railDir))),
                                                m.pos.y - 15,
                                                m.pos.z + (e.boostSpeed * coss(m.faceAngle.y)) + (50 * coss(m.faceAngle.y + (turn90 * e.railDir))),
                                                (200 * sins(m.faceAngle.y - (turn90 * e.railDir))),
                                                0,
                                                (200 * coss(m.faceAngle.y - (turn90 * e.railDir)))
                                            )

    if ray1.surface ~= nil then
        local gotWallAngle = math.s16(atan2s(ray1.surface.normal.z, ray1.surface.normal.x) - 0x8000)
        if m.actionState == 1 then
            m.faceAngle.y = gotWallAngle + (turn90 * e.railDir)
            m.pos.x = ray1.hitPos.x + (2 * sins(gotWallAngle))
            m.pos.z = ray1.hitPos.z + (2 * coss(gotWallAngle))
        end
    else
        m.vel.y = 10
        m.forwardVel = m.forwardVel --40
        play_character_sound(m, CHAR_SOUND_WHOA)
        return set_mario_action(m, ACT_FREEFALL, 0)
    end

    local stepResult = perform_ground_step(m)
    if stepResult == GROUND_STEP_LEFT_GROUND then
        m.vel.y = 10
        m.forwardVel = 40
        return set_mario_action(m, ACT_FREEFALL, 0)
    elseif stepResult == GROUND_STEP_HIT_WALL then
        m.faceAngle.y = m.faceAngle.y + 0x1000
        m.forwardVel = -5
        set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
        return set_mario_action(m, ACT_BACKWARD_GROUND_KB, 0)
    end

    local checkA = m.pos.y - find_floor_height_relative_polar(m, turn90, 30)
    local checkB = m.pos.y - find_floor_height_relative_polar(m, 0 - turn90, 30)
    local height = 10

    if (checkA < height and checkB < height) then
        return set_mario_action(m, ACT_BRAKING, 0)
    end

    local checkFront = m.pos.y - find_floor_height_relative_polar(m, 0, 2)
    local tilt = math.tan(checkFront/2)*6000
    e.gfxY = m.faceAngle.y - math.lerp(math.s16(m.faceAngle.y - e.gfxY), 0, 0.5)
    m.marioObj.header.gfx.angle.x = tilt
    m.marioObj.header.gfx.angle.y = e.gfxY

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_RAIL_GRIND, act_rail_grind)

local function act_screw_spin(m)
    local e = gJerStates[m.playerIndex]
    local o = m.interactObj
    if not o then return end
    set_mario_animation(m, MARIO_ANIM_RUNNING_UNUSED)
    smlua_anim_util_set_animation(m.marioObj, "jb_anim_stomp")
    set_anim_to_frame(m, 0)
    perform_ground_step(m)

    if m.actionState == 0 then
        e.canJernado = true
        e.canBoost = true
        e.canDash = true
        e.screwSpeed = 1500 * (1 - m.actionArg)
        m.vel.x = 0
        m.vel.y = 0
        m.vel.z = 0
        m.actionState = 1
        if m.actionArg == 1 and m.playerIndex == 0 then
            audio_stream_stop(SOUND_JB_BAP)
            audio_sample_stop(SOUND_JB_TRICK)
            audio_sample_play(SOUND_JB_PARRY, m.pos, pause_check())
        end
    end

    m.pos.x = o.oPosX
    m.pos.z = o.oPosZ
    m.pos.y = o.oPosY + 191

    e.gfxY = e.gfxY + e.screwSpeed
    if e.screwSpeed > 1600 then
        o.oWoodenPostOffsetY = o.oWoodenPostOffsetY - e.screwSpeed/2000
    end
    if m.actionArg == 1 and m.actionTimer == 6 then
        play_character_sound(m, CHAR_SOUND_GIDDY)
        e.screwSpeed = 10000
    end

    m.marioObj.header.gfx.pos.x = m.pos.x
    m.marioObj.header.gfx.pos.y = m.pos.y - 4
    m.marioObj.header.gfx.pos.z = m.pos.z

    if o.oWoodenPostOffsetY < -190 then
        o.oWoodenPostOffsetY = -190
        set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
        play_sound(SOUND_GENERAL_POUND_WOOD_POST, m.marioObj.header.gfx.cameraToObject) -- SOUND_GENERAL_BIG_POUND
        if m.actionArg == 1 then
            m.vel.y = 120
            m.faceAngle.y = e.gfxY
            set_mario_action(m, ACT_FORCE_STOMP, 1)
        elseif m.actionArg == 0 then
            m.faceAngle.y = e.gfxY
            set_mario_action(m, ACT_BACKFLIP, 0)
        end
        if (o.parentObj ~= o) then
            play_puzzle_jingle();
            o.parentObj.oChainChompReleaseStatus = CHAIN_CHOMP_RELEASED_TRIGGER_CUTSCENE;
            o.parentObj = o;
        end
    end

    if m.actionArg == 0 then
        if m.input & INPUT_A_PRESSED ~= 0 then
            m.pos.y = m.pos.y + 10
            m.faceAngle.y = m.intendedYaw
            m.forwardVel = 0
            set_mario_action(m, ACT_JUMP, 0)
        elseif m.input & INPUT_B_PRESSED ~= 0 then
            play_sound(SOUND_ACTION_TWIRL, m.marioObj.header.gfx.cameraToObject)
            set_mario_particle_flags(m, PARTICLE_HORIZONTAL_STAR, 0)
            e.screwSpeed = e.screwSpeed + 3000 * (m.flags & MARIO_METAL_CAP ~= 0 and 2 or 1)
            jerComboAdd(m, e, 0, trickPoints["screw"], "Around The World", 0, false)
        else
            e.screwSpeed = math.lerp(e.screwSpeed, 1500, 0.1)
        end
    elseif m.actionArg == 1 then
        play_sound(SOUND_AIR_HEAVEHO_MOVE, m.marioObj.header.gfx.cameraToObject)
        if (m.actionTimer % 4) == 0 then
            set_mario_particle_flags(m, PARTICLE_HORIZONTAL_STAR, 0)
            jerComboAdd(m, e, 0, trickPoints["screw"], "CYCLONE", 0, false)
        end
    end

    m.marioObj.header.gfx.angle.y = e.gfxY
    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_SCREW_SPIN, act_screw_spin)

local function act_pole_grind(m)
    local e = gJerStates[m.playerIndex]
    local o = m.usedObj
    local poleTop = o.oPosY + o.hitboxHeight
    set_mario_animation(m, MARIO_ANIM_START_RIDING_SHELL)
    set_mario_particle_flags(m, PARTICLE_DUST, 0)

    if m.actionState == 0 then
        set_anim_to_frame(m, 0)
        play_character_sound(m, CHAR_SOUND_HAHA)
        m.forwardVel = 0
        m.vel.x = 0
        m.vel.z = 0
        e.prevPosY = 0
        e.canJernado = true
        e.canDash = true
        e.canBoost = true
        e.fuel = e.fuel - fuelCost
        jerComboAdd(m, e, 1, trickPoints["pole"], "Whirlybird", 2, false)
        set_mario_particle_flags(m, PARTICLE_HORIZONTAL_STAR, 0)
        m.actionState = 1
    end

    if m.actionTimer <= 1 then
        e.gfxY = 0x20000
    end

    if m.actionTimer < 15 then
        jerDoBoostParticles(m,
            0,
            2,
            math.random(-0x1500, 0x1500),
            math.random(30, 35),
            math.random(-20, 20)
        )
        --set_mario_particle_flags(m, PARTICLE_FIRE, 0)
    elseif m.actionTimer % 5 == 0 then
        jerComboAdd(m, e, 0, trickPoints["grind"], "Just One Wing", 0, false)
    end

    if m.pos.y > poleTop then -- reached top
        return set_mario_action(m, ACT_BACKFLIP, 0)
    elseif m.vel.y < 0 then -- hit roof
        m.marioObj.oMarioPolePos = m.marioObj.oMarioPolePos - 50
        return set_mario_action(m, ACT_GRAB_POLE_SLOW, 0)
    elseif m.input & INPUT_A_PRESSED ~= 0 then -- ended early
        m.pos.x = m.pos.x + (-100 * sins(m.faceAngle.y))
        m.pos.z = m.pos.z + (-100 * coss(m.faceAngle.y))
        m.forwardVel = -30
        set_mario_action(m, ACT_BACKWARD_ROLLOUT, 0)
    else
        m.pos.x = o.oPosX
        m.pos.z = o.oPosZ
        m.vel.y = 35
        m.marioObj.oMarioPolePos = m.marioObj.oMarioPolePos + m.vel.y
        play_sound(SOUND_MOVING_TERRAIN_SLIDE, m.marioObj.header.gfx.cameraToObject)
    end

    perform_air_step(m, 0)

    e.gfxY = math.lerp(e.gfxY, 0, 0.1)
    m.marioObj.header.gfx.angle.y = m.faceAngle.y + e.gfxY
    m.marioObj.header.gfx.angle.x = -turn90

    m.marioObj.header.gfx.pos.x = m.pos.x
    m.marioObj.header.gfx.pos.y = m.pos.y
    m.marioObj.header.gfx.pos.z = m.pos.z

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_POLE_GRIND, act_pole_grind)

local function act_evilswag_shell_ride(m)
    local e = gJerStates[m.playerIndex]
    local o = obj_get_nearest_object_with_behavior_id(m.marioObj, id_bhvKoopaShell)
    local angleDiff = math.abs(math.s16(m.intendedYaw - e.shellAngle))
    local turnRate = (m.input & INPUT_Z_DOWN ~= 0) and 0x200 or 0x800
    local driftThreshold = 30

    --center_free_camera()
    --center_rom_hack_camera()

    update_shell_speed(m)
    set_mario_animation(m, MARIO_ANIM_RIDING_SHELL)
    if m.actionState == 0 then
        e.shellAngle = m.faceAngle.y
        e.gfxY = m.faceAngle.y
        e.driftTimer = 0
        e.shellBoost = 0
        m.actionState = 1
    end

    if m.input & INPUT_A_PRESSED ~= 0 then
        m.faceAngle.y = e.gfxY
        m.vel.y = 30 + math.abs(m.forwardVel/2)
        if e.driftTimer >= driftThreshold then
            m.forwardVel = m.forwardVel + 5
            m.faceAngle.y = e.gfxY
            return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, 1)
        else
            return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, ARG_SHELL_JUMP)
        end
    end
    if m.controller.buttonPressed & X_BUTTON ~= 0 then
        mario_stop_riding_object(m)
        play_sound(SOUND_OBJ_GOOMBA_WALK, m.marioObj.header.gfx.cameraToObject)
        set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
        e.hasShell = true
        e.shellHudTimer = shellHudTimerMax
        m.faceAngle.y = e.gfxY
        if m.forwardVel < 24 then
            mario_set_forward_vel(m, 24)
        end
        return set_mario_action(m, ACT_SLIDE_KICK_SLIDE, 0)
    end

    if angleDiff > 6000 and m.forwardVel >= 30 then
        e.driftTimer = e.driftTimer + 1
        if e.driftTimer < driftThreshold then
            spawn_mist_particles_variable(3, 0, 8)
        else
            set_mario_particle_flags(m, PARTICLE_TRIANGLE, 0)
        end
    elseif e.driftTimer > 0 then
        if e.driftTimer >= driftThreshold then
            play_character_sound(m, CHAR_SOUND_YAHOO_WAHA_YIPPEE)
            jerComboAdd(m, e, 1, trickPoints["trick"], "Mini-turbo", 1, false)
            set_anim_to_frame(m, 0)
            e.shellBoost = 35
        end
        e.driftTimer = 0
    end
    if e.shellBoost > 0 then
        e.shellBoost = e.shellBoost - 1
        play_sound(SOUND_AIR_BOWSER_SPIT_FIRE, m.marioObj.header.gfx.cameraToObject)
        jerDoBoostParticles(m,
            160,
            3,
            math.random(-0x4000, -0x2000),
            math.random(30, 35),
            math.random(-20, 20)
        )
        --set_mario_particle_flags(m, PARTICLE_FIRE, 0)
    end
    mario_set_forward_vel(m, math.clamp(m.forwardVel, -64, 64) + e.shellBoost)

    local stepResult = perform_ground_step(m)
    if stepResult == GROUND_STEP_LEFT_GROUND then
        if m.prevAction == ACT_RIDING_SHELL_GROUND then
            set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
            m.vel.y = 10
            return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, 2)
        else
            m.vel.y = 0
            m.faceAngle.y = e.gfxY
            return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, ARG_SHELL_JUMP);
        end
    elseif stepResult == GROUND_STEP_HIT_WALL then
        if m.wall == nil then
            e.gfxY = e.gfxY - 0x8000
            e.shellAngle = e.gfxY
        elseif m.forwardVel > 0 then
            play_sound((m.flags & MARIO_METAL_CAP ~= 0 and SOUND_ACTION_METAL_BONK or SOUND_ACTION_BONK), m.marioObj.header.gfx.cameraToObject);
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            m.forwardVel = -30
            m.vel.y = 30
            return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, ARG_SHELL_BUMP)
        end
    end

    if (m.floor.type == SURFACE_BURNING) then
        play_sound(SOUND_MOVING_RIDING_SHELL_LAVA, m.marioObj.header.gfx.cameraToObject);
    else
        play_sound(SOUND_MOVING_TERRAIN_RIDING_SHELL + m.terrainSoundAddend, m.marioObj.header.gfx.cameraToObject);
    end

    e.shellX = math.lerp(e.shellX, 0, 0.2)
    e.shellZ = math.lerp(e.shellZ, 0, 0.2)
    e.gfxY = approach_s16_symmetric(e.gfxY, m.intendedYaw, turnRate)
    e.shellAngle = approach_s16_symmetric(e.shellAngle, e.gfxY, turnRate*0.5)

    m.marioObj.header.gfx.angle.y = e.gfxY
    m.faceAngle.y = e.shellAngle
    o.oFaceAnglePitch = e.shellX
    o.oFaceAngleRoll = e.shellZ

    --tilt_body_ground_shell(m, startYaw)
    m.marioObj.header.gfx.angle.z = math.clamp(math.s16(e.gfxY - e.shellAngle), -0x1000, 0x1000)
    m.marioObj.header.gfx.pos.y =  m.pos.y + 42

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_EVILSWAG_SHELL_RIDE, act_evilswag_shell_ride, INT_FAST_ATTACK_OR_SHELL)

local function act_evilswag_shell_jump(m)
    local e = gJerStates[m.playerIndex]
    local o = obj_get_nearest_object_with_behavior_id(m.marioObj, id_bhvKoopaShell)
    if not o then return end
    if m.actionArg == nil then m.actionArg = -1 end
    local setAnim = "jb_anim_shell_ride_jump"
    local setHands = MARIO_HAND_OPEN

    if m.actionArg > 0 and trickTableShell[m.actionArg] ~= nil then
        setAnim = trickTableShell[m.actionArg].anim
        setHands = m.marioObj.header.gfx.animInfo.animFrame < 20 and trickTableShell[m.actionArg].hand or MARIO_HAND_OPEN
    end

    m.marioBodyState.handState = setHands
    set_mario_animation(m, MARIO_ANIM_RUNNING_UNUSED);
    smlua_anim_util_set_animation(m.marioObj, setAnim)
    update_air_without_turn(m);

    if m.actionState == 0 then
        if m.actionArg > 0 and trickTableShell[m.actionArg] ~= nil then
            e.gfxY = trickTableShell[m.actionArg].marioRotY
            e.shellX = trickTableShell[m.actionArg].shellRotX
            e.shellZ = trickTableShell[m.actionArg].shellRotZ
            jerComboAdd(m, e, 1, trickPoints["ollie"], trickTableShell[m.actionArg].name, 2, false)
            play_character_sound(m, CHAR_SOUND_YAHOO_WAHA_YIPPEE)
        elseif m.actionArg == ARG_SHELL_BUMP then
            play_character_sound(m, CHAR_SOUND_DOH)
        elseif m.actionArg == ARG_SHELL_JUMP then
            play_mario_sound(m, SOUND_ACTION_TERRAIN_JUMP, 0);
        end
        set_anim_to_frame(m, 0)
        m.actionState = 1
    end

    local stepResult = perform_air_step(m, 0)
    if stepResult == AIR_STEP_LANDED then
        set_mario_action(m, ACT_EVILSWAG_SHELL_RIDE, 0)
    elseif stepResult == AIR_STEP_HIT_WALL then
        local wallAngle = m.wall ~= nil and (atan2s(m.wall.normal.z, m.wall.normal.x)) or m.faceAngle.y
        if m.wall ~= nil then
            e.prevAngle = m.wall ~= nil and math.s16((wallAngle + 0x8000) - m.faceAngle.y) or 0
            e.prevVel = m.forwardVel
            m.forwardVel = -15
            m.vel.y = 5
            m.actionState = 2
            m.actionTimer = 0
            m.actionArg = ARG_SHELL_JUMP
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            play_character_sound(m, CHAR_SOUND_UH)
            play_sound(SOUND_ACTION_BONK, m.marioObj.header.gfx.cameraToObject)
        end
        m.faceAngle.y = wallAngle + 0x8000
    elseif stepResult == AIR_STEP_HIT_LAVA_WALL then
        return lava_boost_on_wall(m)
    end

    if m.actionState == 2 and m.actionTimer <= 5 and m.actionArg ~= ARG_SHELL_BUMP and m.pos.y > (m.floorHeight + 50) then
        if m.input & INPUT_A_PRESSED ~= 0 then
            m.faceAngle.y = m.faceAngle.y + 0x8000 + e.prevAngle
            if m.actionTimer == 0 then
                m.actionState = 0
                m.actionArg = 3
            else
                m.actionArg = ARG_SHELL_JUMP
                play_character_sound(m, CHAR_SOUND_YAH_WAH_HOO)
                set_anim_to_frame(m, 0)
            end
            m.forwardVel = m.actionTimer == 0 and e.prevVel or 40
            m.vel.y = 30 + math.abs(m.forwardVel/2)
        end
    end
    if m.controller.buttonPressed & X_BUTTON ~= 0 then
        mario_stop_riding_object(m)
        play_sound(SOUND_OBJ_GOOMBA_WALK, m.marioObj.header.gfx.cameraToObject)
        set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
        e.hasShell = true
        e.shellHudTimer = shellHudTimerMax
        return set_mario_action(m, ACT_FORWARD_ROLLOUT, 0)
    end

    m.peakHeight = m.pos.y
    e.gfxY = math.lerp(e.gfxY, 0, 0.2)
    e.shellX = math.lerp(e.shellX, 0, 0.2)
    e.shellZ = math.lerp(e.shellZ, 0, 0.2)
    m.faceAngle.y = approach_s16_symmetric(m.faceAngle.y, m.intendedYaw, 0x200)

    o.oFaceAnglePitch = e.shellX
    o.oFaceAngleRoll = e.shellZ

    m.marioObj.header.gfx.angle.y = m.faceAngle.y + e.gfxY
    m.marioObj.header.gfx.pos.y =  m.pos.y + 42
    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_EVILSWAG_SHELL_JUMP, act_evilswag_shell_jump, INT_FAST_ATTACK_OR_SHELL)

local function act_hort(m)
    local e = gJerStates[m.playerIndex]
    local s = gPlayerSyncTable[m.playerIndex]
    local stepResult = nil
    local turnRate = -10
    local animRate = 16
    local addSpeed = 0.2

    if m.playerIndex == 0 then
        if s.hortActive == 0 then
            m.forwardVel = e.hort.speed
            m.faceAngle.y = e.hort.fakeYaw
            spawn_mist_particles()
            return set_mario_action(m, ACT_FORWARD_ROLLOUT, 0)
        end
    end
    if m.playerIndex == 0 and m.capTimer <= 1 then
        jerEndHort(m)
    end

    if m.actionState == 0 then
        if m.actionTimer == 0 then
            m.marioObj.header.gfx.animInfo.animID = -1
            e.hort.slowpokes = 0
        end
        set_mario_animation(m, MARIO_ANIM_BREAKDANCE)
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_hort_start")
        jerSetHatState(m, JB_HAT_STATE_HAND)
        e.hort.speed = 0
        e.hort.steer = 0
        m.vel.x = 0
        m.vel.y = 0
        m.vel.z = 0
        m.forwardVel = 0
        if m.actionTimer == 24 then
            spawn_mist_particles()
            play_character_sound(m, CHAR_SOUND_TWIRL_BOUNCE)
            m.actionState = 1
            m.actionArg = 1
            --m.faceAngle.y = m.intendedYaw
            e.hort.realYaw = m.faceAngle.y
            e.hort.fakeYaw = m.faceAngle.y
            m.vel.y = 40
            e.hort.speed = 40
        end
    end

    if m.actionState == 1 then
        --e.prevPosY = m.pos.y
        if m.actionArg == 0 then
            --set_mario_animation(m, MARIO_ANIM_SLIDING_ON_BOTTOM_WITH_LIGHT_OBJ)
            jerSetHatState(m, JB_HAT_STATE_HEAD)
            set_mario_anim_with_accel(m, MARIO_ANIM_RUNNING_UNUSED, math.clamp(e.hort.speed * 0x300 * animRate, 0x1000 * animRate, 0x10000 * animRate))
            stepResult = perform_ground_step(m)
            if stepResult == GROUND_STEP_LEFT_GROUND then
                m.actionArg = 1
                m.vel.y = -10
                m.marioObj.header.gfx.animInfo.animID = -1
            elseif m.input & INPUT_A_PRESSED ~= 0 then
                m.actionArg = 2
                e.hort.steer = 0
                m.vel.y = 40 + (e.hort.speed/4)
                m.marioObj.header.gfx.animInfo.animID = -1
                play_character_sound(m, CHAR_SOUND_YAH_WAH_HOO)
            elseif m.input & INPUT_Z_DOWN ~= 0 and e.hort.speed > 10 then
                e.hort.speed = math.lerp(e.hort.speed, -10, 0.1)
            end
            if e.hort.speed > 45 then
                if m.actionTimer % 2 == 0 then
                    set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
                end
            else
                set_mario_particle_flags(m, PARTICLE_DUST, 0)
                addSpeed = 2
            end
            if e.hort.speed >= 59.8 then
                smlua_anim_util_set_animation(m.marioObj, "jb_anim_hort_ride_fast")
                jerSetHatState(m, JB_HAT_STATE_HAND)
            else
                smlua_anim_util_set_animation(m.marioObj, "jb_anim_hort_ride")
                jerSetHatState(m, JB_HAT_STATE_HEAD)
            end
            if m.marioObj.header.gfx.animInfo.animFrame == 0 then
                audio_stream_play(SOUND_JB_HORT_GALLOP, true, pause_check())
            end
            local cameraFactor = math.clamp(((1000/dist_between_object_and_point(m.marioObj, gLakituState.pos.x, gLakituState.pos.y, gLakituState.pos.z)) * 0.3) + 0.4, 0.2, 0.7)
            audio_stream_set_frequency(SOUND_JB_HORT_GALLOP, math.clamp((e.hort.speed/120) + 0.8, 0.5, 2))
            audio_stream_set_volume(SOUND_JB_HORT_GALLOP, pause_check() * cameraFactor)
            m.marioObj.header.gfx.angle.z = e.hort.steer * -5
            --m.marioObj.header.gfx.angle.x = 0x2000
            --m.marioObj.header.gfx.pos.y = m.pos.y + 100 + math.sin(m.actionTimer * (m.input & INPUT_Z_DOWN ~= 0 and 0.6 or 1.3)) * 15
        else
            set_mario_animation(m, MARIO_ANIM_DOUBLE_JUMP_RISE)
            smlua_anim_util_set_animation(m.marioObj, "jb_anim_hort_jump")
            jerSetHatState(m, JB_HAT_STATE_HEAD)
            stepResult = perform_air_step(m, 0)
            if stepResult == AIR_STEP_LANDED then
                m.vel.y = 0
                m.actionArg = 0
            elseif stepResult == AIR_STEP_HIT_WALL and e.hort.speed > 20 then
                m.vel.y = 5
                e.hort.speed = -20
                play_sound(SOUND_ACTION_BOUNCE_OFF_OBJECT, m.marioObj.header.gfx.cameraToObject)
                set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            end
            e.hort.speed = e.hort.speed * 0.99
            if m.actionArg == 2 and m.vel.y > 10 then
                if m.input & INPUT_A_DOWN ~= 0 then
                    m.vel.y = m.vel.y + 1
                else
                    m.vel.y = m.vel.y * 0.2
                end
            end
            turnRate = -0x2
            addSpeed = 0
        end
        if m.playerIndex == 0 then
            e.hort.speed = math.clamp(e.hort.speed + addSpeed, -40, 60)--math.clamp((e.hort.speed - 0.2 + (e.prevPosY - m.pos.y)/3), 30, 200)
            e.hort.steer = math.lerp(e.hort.steer, m.controller.stickX * turnRate, 0.2)
            e.hort.realYaw = math.lerp(e.hort.realYaw, e.hort.fakeYaw, 0.15)
            e.hort.fakeYaw = e.hort.fakeYaw + e.hort.steer
        end
        mario_set_forward_vel(m, e.hort.speed)
        m.faceAngle.y = e.hort.realYaw
        m.marioObj.header.gfx.angle.y = e.hort.fakeYaw
    end

    m.marioBodyState.handState = MARIO_HAND_FISTS
    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_HORT, act_hort, INT_FAST_ATTACK_OR_SHELL)

local FORCE_STOMP_STATE_INIT = 0
local FORCE_STOMP_STATE_STALL = 1
local FORCE_STOMP_STATE_BOUNCE = 2

local function bhv_force_stomp_genaric(m, e, o, state)
    if state == FORCE_STOMP_STATE_INIT then

    elseif state == FORCE_STOMP_STATE_STALL then
        m.pos.x = o.oPosX
        m.pos.z = o.oPosZ
        if obj_has_behavior_id(o, id_bhvWoodenPost) == 0 then
            m.pos.y = o.oPosY + o.hitboxHeight
        end
    elseif state == FORCE_STOMP_STATE_BOUNCE then
        -- Emulate Ground Pound
        o.oInteractStatus = ATTACK_GROUND_POUND_OR_TWIRL + (INT_STATUS_INTERACTED | INT_STATUS_WAS_ATTACKED)
        -- Calculate spring off velocity
        local vel = math.sqrt(m.vel.x^2 + m.vel.y^2 + m.vel.z^2) + 0 -- the humble plus 10
        m.vel.y = vel * (1 - m.intendedMag/32*0.5)
        m.forwardVel = vel * (m.intendedMag/32)
        m.faceAngle.y = m.intendedYaw
        if m.actionArg == 1 then
            play_character_sound(m, CHAR_SOUND_SPINJUMP)
        end
    end
end

local function bhv_force_stomp_bully(m, e, o, state)
    if state == FORCE_STOMP_STATE_INIT then
        o.oForwardVel = 0
    elseif state == FORCE_STOMP_STATE_STALL then
        m.pos.x = o.oPosX - sins(m.faceAngle.y)*o.hitboxRadius*0.5
        m.pos.y = o.oPosY + o.hitboxHeight*0.75
        m.pos.z = o.oPosZ - coss(m.faceAngle.y)*o.hitboxRadius*0.5
        m.marioObj.header.gfx.angle.x = -0x2000
    elseif state == FORCE_STOMP_STATE_BOUNCE then
        -- Calculate spring off velocity
        local vel = math.sqrt(m.vel.x^2 + m.vel.y^2 + m.vel.z^2)
        o.oAction = BULLY_ACT_KNOCKBACK
        o.oBullyMarioCollisionAngle = m.intendedYaw + 0x8000
        o.oMoveAngleYaw = m.intendedYaw + 0x8000
        o.oVelY = 10
        o.oForwardVel = vel * (m.actionArg == 1 and 2 or 1) * -1

        m.vel.y = 30
        m.forwardVel = -30
        m.faceAngle.y = m.intendedYaw
        --if e.spinInput ~= 0 then
            --o.oForwardVel = vel * (m.actionArg == 1 and 2.5 or 1.5) * -1
            --m.pos.y = m.pos.y + o.hitboxHeight
            --set_mario_action(m, ACT_SPINJUMP, m.actionArg)
            --if m.actionArg == 1 then
            --    m.vel.y = 50
            --    jerComboAdd(m, e, 0, 10, "", 0, false)
            --    return "SHRIMPNADO!!!"
            --else
            --    jerComboAdd(m, e, 0, 5, "", 0, false)
            --    return "Glidin' on Justice"
            --end
        --else
        if m.actionArg == 1 then
            return "EVICTION NOTICE"
        end
        return "Glidin' on Justice"
    end
end

local forceStompBhvs = {
    [id_bhvBobomb] = function (m, e, o, state)
        if state == FORCE_STOMP_STATE_INIT then
            o.oBobombFuseLit = 1
            o.oBobombFuseTimer = 141
        end
        bhv_force_stomp_genaric(m, e, o, state)
    end,
    [id_bhvToadMessage] = function (m, e, o, state)

        if state == FORCE_STOMP_STATE_STALL then
            m.pos.x = o.oPosX
            m.pos.y = o.oPosY + o.hitboxHeight
            m.pos.z = o.oPosZ
        elseif state == FORCE_STOMP_STATE_BOUNCE then
            -- Calculate spring off velocity
            local vel = math.sqrt(m.vel.x^2 + m.vel.y^2 + m.vel.z^2) + 0 -- the humble plus 10
            m.vel.y = vel * (1 - m.intendedMag/32*0.5)
            m.forwardVel = vel * (m.intendedMag/32)
            m.faceAngle.y = m.intendedYaw
            if m.actionArg ~= 1 then
                o.oPosY = o.oPosY - o.hitboxHeight*0.75
                play_sound(gCharacters[CT_TOAD].soundAttacked, {x = o.oPosX, y = o.oPosY, z = o.oPosZ})
            else
                spawn_non_sync_object(id_bhvExplosion, E_MODEL_EXPLOSION, o.oPosX, o.oPosY, o.oPosZ, function(o)

                end)
                play_sound(gCharacters[CT_TOAD].soundWaaaooow, {x = o.oPosX, y = o.oPosY, z = o.oPosZ})
                obj_mark_for_deletion(o)
            end

            return "Friendly Fire"
        end
    end,
    [id_bhvBreakableBoxSmall] = function(m, e, o, state)
        if state == FORCE_STOMP_STATE_INIT then
            o.oForwardVel = 0
        elseif state == FORCE_STOMP_STATE_STALL then
            m.pos.x = o.oPosX - sins(m.faceAngle.y)*o.hitboxRadius*0.5
            m.pos.y = o.oPosY + o.hitboxHeight*0.75
            m.pos.z = o.oPosZ - coss(m.faceAngle.y)*o.hitboxRadius*0.5
            m.marioObj.header.gfx.angle.x = -0x2000
        elseif state == FORCE_STOMP_STATE_BOUNCE then
            -- Calculate spring off velocity
            local vel = -math.sqrt(m.vel.x^2 + m.vel.y^2 + m.vel.z^2)
            o.oMoveAngleYaw = m.intendedYaw + 0x8000
            if m.actionArg == 1 then
                o.oForwardVel = vel * 2
                return "SAME DAY SHIPPING"
            else
                o.oForwardVel = vel
                return "Special Delivery"
            end

            m.vel.y = 30
            m.forwardVel = -30
            m.faceAngle.y = m.intendedYaw
        end
    end,
    [id_bhvJumpingBox] = function(m, e, o, state)
        if state == FORCE_STOMP_STATE_INIT then
            o.oVelY = 50
        elseif state == FORCE_STOMP_STATE_STALL then
            m.pos.x = o.oPosX
            m.pos.y = o.oPosY + o.hitboxHeight
            m.pos.z = o.oPosZ
        elseif state == FORCE_STOMP_STATE_BOUNCE then
            -- Emulate Ground Pound
            for i=0, 4 do
                spawn_sync_object(id_bhvSingleCoinGetsSpawned, E_MODEL_YELLOW_COIN, o.oPosX, o.oPosY, o.oPosZ, nil)
            end
            obj_mark_for_deletion(o)
            set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
            -- Calculate spring off velocity
            local vel = math.sqrt(m.vel.x^2 + m.vel.y^2 + m.vel.z^2) + 0 -- the humble plus 10
            m.vel.y = vel * 2
            m.forwardVel = 0
            m.faceAngle.y = m.intendedYaw
        end
    end,
    [id_bhvBowserBodyAnchor] = function(m, e, o, state)
        local oBoswer = o.parentObj
        if state == FORCE_STOMP_STATE_INIT then
        elseif state == FORCE_STOMP_STATE_STALL then
            m.pos.x = o.oPosX
            m.pos.y = o.oPosY + o.hitboxHeight
            m.pos.z = o.oPosZ
            oBoswer.oVelY = 0
        elseif state == FORCE_STOMP_STATE_BOUNCE then
            if oBoswer.oAction ~= 19 and oBoswer.oAction ~= 4 and oBoswer.oAction ~= 12 then
                oBoswer.oMoveFlags = 0
                oBoswer.oSubAction = 0
                oBoswer.oFaceAngleYaw = m.intendedYaw + 0x8000
                oBoswer.oMoveAngleYaw = m.intendedYaw + 0x8000
                if oBoswer.oAction == 1 and o.oPosY > find_floor(o.oPosX, o.oPosY, o.oPosZ) + 150 then
                    -- Spike Bowser after pop
                    play_character_sound(m, CHAR_SOUND_SO_LONGA_BOWSER)
                    m.vel.y = 30
                    m.forwardVel = -30
                    m.faceAngle.y = m.intendedYaw

                    oBoswer.oVelY = -80
                    oBoswer.oForwardVel = -80
                    return "Bada-Boom!"
                else
                    -- Pop bowser into the air
                    m.vel.y = 100
                    m.forwardVel = -30
                    m.faceAngle.y = m.intendedYaw
                    
                    oBoswer.oAction = 1
                    oBoswer.oVelY = 125
                    oBoswer.oForwardVel = -30
                    return "Bada-Bing"
                end
            else
                m.vel.y = 30
                m.forwardVel = -50
                if m.actionArg == 0 then
                    return "Fumbler Special"
                elseif m.actionArg == 1 then
                    return "BIG MISSER"
                end
            end
        end
    end,
    [id_bhvWoodenPost] = function (m, e, o, state)
        bhv_force_stomp_genaric(m, e, o, state)
    end,
    [id_bhvMasterCapBox] = function (m, e, o, state)
        if state == FORCE_STOMP_STATE_INIT then
            o.oForwardVel = 0
        elseif state == FORCE_STOMP_STATE_STALL then
            m.faceAngle.y = o.oFaceAngleYaw + 0x8000
            m.pos.x = o.oPosX - sins(m.faceAngle.y)*o.hitboxRadius*0.6
            m.pos.y = o.oPosY + o.hitboxHeight*0.75
            m.pos.z = o.oPosZ - coss(m.faceAngle.y)*o.hitboxRadius*0.6
            m.marioObj.header.gfx.angle.x = -0x4000
            m.marioObj.header.gfx.angle.y = m.faceAngle.y
        elseif state == FORCE_STOMP_STATE_BOUNCE then
            -- Calculate spring off velocity
            o.oAction = 3
            audio_stream_play(SOUND_JB_CROWD, false, pause_check()*0.7)
            jerComboAdd(m, e, 0, 300, "Start Your Engines!", 0, false)
            m.vel.y = 30
            m.forwardVel = -15
            m.faceAngle.y = m.intendedYaw
        end

        return "Start Your Engines!"
    end,
}

local forceStompInteracts = {
    [INTERACT_KOOPA] = bhv_force_stomp_genaric,
    [INTERACT_BOUNCE_TOP] = bhv_force_stomp_genaric,
    [INTERACT_BOUNCE_TOP2] = bhv_force_stomp_genaric,
    [INTERACT_HIT_FROM_BELOW] = bhv_force_stomp_genaric,

    [INTERACT_BULLY] = bhv_force_stomp_bully,
}

---@param o Object
---@return function?
-- Gets extra logic ran 
local function obj_get_force_stomp_func(o)
    for bhv, func in pairs(forceStompBhvs) do
        if obj_has_behavior_id(o, bhv) ~= 0 then
            return func
        end
    end
    for int, func in pairs(forceStompInteracts) do
        if o.oInteractType & int ~= 0 then
            return func
        end
    end
end

local function act_force_stomp(m)
    local e = gJerStates[m.playerIndex]
    local o = m.interactObj
    if not o then return end
    local forceStompFunc = obj_get_force_stomp_func(o) or bhv_force_stomp_genaric
    local anim = m.actionArg > 0 and "jb_anim_stomp_fish" or "jb_anim_stomp"

    set_mario_animation(m, MARIO_ANIM_GROUND_POUND_LANDING)
    smlua_anim_util_set_animation(m.marioObj, anim)
    m.marioBodyState.handState = MARIO_HAND_OPEN
    if not o then return end
    if m.actionState == 0 then
        set_anim_to_frame(m, 0)
        if m.actionArg == 1 and m.playerIndex == 0 then
            audio_stream_stop(SOUND_JB_BAP)
            audio_sample_stop(SOUND_JB_TRICK)
            audio_sample_play(SOUND_JB_PARRY, m.pos, pause_check())
        end
        forceStompFunc(m, e, o, FORCE_STOMP_STATE_INIT)
        m.actionState = 1
    elseif m.actionTimer < 10 then
        forceStompFunc(m, e, o, FORCE_STOMP_STATE_STALL)
    elseif m.actionTimer == 10 then
        set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
        local trickName = forceStompFunc(m, e, o, FORCE_STOMP_STATE_BOUNCE)
        if m.actionArg == 1 then
            jerComboAdd(m, e, 0, trickPoints["forcestomp"] * 2, trickName and string.upper(trickName) or "LIMIT BREAK", 2, false)
        elseif m.actionArg == 0 then
            jerComboAdd(m, e, 0, trickPoints["forcestomp"], trickName or "Boot Fuel", 2, false)
        end
        -- Reset Air Vars
        e.canJernado = true
        e.canDash = true
        e.canBoost = true
        m.actionState = 2
    else
        local stepResult = common_air_action_step(m, ACT_FREEFALL_LAND, MARIO_ANIM_GROUND_POUND_LANDING, AIR_STEP_CHECK_LEDGE_GRAB)
        if stepResult == AIR_STEP_GRABBED_LEDGE then
            m.marioObj.header.gfx.animInfo.animID = -1
        end
        if m.input & INPUT_B_PRESSED ~= 0 then
            set_mario_action(m, ACT_TRICK, math.random(0, #trickTable))
        end
    end

    if m.actionState < 2 then
        m.marioObj.header.gfx.pos.x = m.pos.x
        m.marioObj.header.gfx.pos.y = m.pos.y
        m.marioObj.header.gfx.pos.z = m.pos.z
    end

    m.actionTimer = m.actionTimer + 1
    return 0
end
hook_mario_action(ACT_FORCE_STOMP, act_force_stomp)

-------------
-- UPDATES --
-------------

local comboPreserveActions = {
    [ACT_BUTT_SLIDE]            = true,
    [ACT_DIVE_SLIDE]            = true,
    [ACT_SLIDE_KICK]            = true,
    [ACT_SLIDE_KICK_SLIDE]      = true,
    [ACT_BREAK_DOWN]            = true,
    [ACT_RAIL_GRIND]            = true,
    [ACT_LEDGE_GRAB]            = false,
    [ACT_STOMACH_SLIDE]         = true,
    [ACT_READING_SIGN]          = true,
    [ACT_READING_NPC_DIALOG]    = true,
    [ACT_STAR_DANCE_NO_EXIT]    = true,
    [ACT_STAR_DANCE_EXIT]       = true,
    [ACT_PULLING_DOOR]          = true,
    [ACT_PUSHING_DOOR]          = true,
    [ACT_WARP_DOOR_SPAWN]       = true,
    [ACT_DISAPPEARED]           = true,
    [ACT_EVILSWAG_SHELL_RIDE]   = true,
    [ACT_HORT]                  = true,
}

local actionChecks = nil
local isKirby = false
local function jb_update(m)
    local e = gJerStates[m.playerIndex]
    local s = gPlayerSyncTable[m.playerIndex]
    e.isKirby = isKirby
    local capCheck = m.flags & MARIO_CAP_ON_HEAD ~= 0
    actionChecks = {
        [ACT_JUMP]              = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_FREEFALL]          = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_WALL_KICK_AIR]     = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_SIDE_FLIP]         = {dash = true,                 boost = true,                   jernado = m.actionArg ~= 73,    trick = true                },
        [ACT_BACKFLIP]          = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_FORWARD_ROLLOUT]   = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_BACKWARD_ROLLOUT]  = {dash = (m.vel.y < -10),      boost = true,                   jernado = true,                 trick = true                },
        [ACT_TWIRLING]          = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_TOP_OF_POLE_JUMP]  = {dash = true,                 boost = true,                   jernado = true,                 trick = true                },
        [ACT_JERNADO]           = {dash = true,                 boost = true,                   jernado = false,                trick = true                },
        [ACT_DASH]              = {dash = false,                boost = true,                   jernado = true,                 trick = true                },
        [ACT_WALKING]           = {dash = false,                boost = true,                   jernado = false,                trick = false               },
        [ACT_IDLE]              = {dash = false,                boost = true,                   jernado = false,                trick = false               },
        [ACT_PANTING]           = {dash = false,                boost = true,                   jernado = false,                trick = false               },
        [ACT_GROUND_POUND]      = {dash = false,                boost = false,                  jernado = true,                 trick = false               },
        [ACT_BUTT_SLIDE_AIR]    = {dash = false,                boost = false,                  jernado = false,                trick = true                },
        [ACT_FORCE_STOMP]       = {dash = (m.actionTimer > 12), boost = (m.actionTimer > 12),   jernado = (m.actionTimer > 12), trick = (m.actionTimer > 12)},
    }

    e.fuel = math.clamp(e.fuel, 0, fuelMax)
    e.fuelLerp = math.lerp(e.fuelLerp, e.fuel, 0.2)
    mario_update_spin_input(m)
    if m.action == ACT_GROUND_POUND then
        m.marioObj.header.gfx.angle.y = m.faceAngle.y
    end
    if m.numStars >= 30 then
        fuelMax = fuelMaxInc * 3
    elseif m.numStars >= 15 then
        fuelMax = fuelMaxInc * 2
    else
        fuelMax = fuelMaxInc
    end
    if loaded == false then
        if m.numStars >= 30 then
            e.fuel = 300
        end
        loaded = true
    end


    -- jernado
    if (actionChecks[m.action] ~= nil and actionChecks[m.action].jernado) and e.canJernado and e.spinInput ~= 0 and m.pos.y > m.floorHeight then
        if m.action ~= ACT_SIDE_FLIP or m.marioObj.header.gfx.animInfo.animFrame >= 10 then
            set_mario_action(m, ACT_JERNADO, 0)
            e.canJernado = false
        end
    end

    -- boost
    if isKirby and m.action & ACT_FLAG_AIR == 0 then
        e.canBoost = true
        e.fuel = fuelMax*0.5
    end
    if (actionChecks[m.action] ~= nil and actionChecks[m.action].boost) and e.canBoost and m.controller.buttonPressed & L_TRIG ~= 0 and e.fuel > 0 and capCheck and (not isKirby or m.action & ACT_FLAG_AIR ~= 0) then
        set_mario_action(m, ACT_BOOST, 0)
        m.marioObj.header.gfx.animInfo.animID = -1
        set_anim_to_frame(m, 0)
        m.vel.y = 5
        m.pos.y = m.pos.y + 50
        m.actionTimer = 0
        e.boostSpeed = m.forwardVel
        e.gfxY = 0
        e.canBoost = false
    end

    -- Cut off to simplify moveset for kirby
    if isKirby then return end

    -- running tilt
    if m.action == ACT_WALKING then
        if m.marioObj.header.gfx.animInfo.animID == MARIO_ANIM_RUNNING then
            e.gfxZ = approach_s16_symmetric(e.gfxZ, m.marioBodyState.torsoAngle.z, 0x200)
            m.marioObj.header.gfx.angle.z = e.gfxZ
        end
    end
    --slide kick
    if m.action == ACT_SLIDE_KICK then
        --m.slideVelX = m.slideVelX * 3
        --m.slideVelZ = m.slideVelZ * 3

        if m.input & INPUT_Z_DOWN ~= 0 and m.pos.y == m.floorHeight then
            m.action = ACT_SLIDE_KICK_SLIDE
            set_mario_particle_flags(m, PARTICLE_MIST_CIRCLE, 0)
        end
    end
    if (m.action == ACT_JUMP_LAND or m.action == ACT_FREEFALL_LAND) then
        if m.input & INPUT_Z_PRESSED ~= 0 then
            set_mario_action(m, ACT_SLIDE_KICK, 0)
        elseif m.input & INPUT_Z_DOWN ~= 0 then
            set_mario_action(m, ACT_SLIDE_KICK_SLIDE, 0)
        end
    end
    -- break down
    if m.action == ACT_SLIDE_KICK_SLIDE then
        if m.floor.type ~= SURFACE_CLASS_SLIPPERY and m.floor.type ~= SURFACE_CLASS_VERY_SLIPPERY then
            m.slideVelZ = m.slideVelZ * 1.05
            m.slideVelX = m.slideVelX * 1.05
        else
            m.slideVelZ = m.slideVelZ * 1.01
            m.slideVelX = m.slideVelX * 1.01
        end
        if m.controller.buttonDown & L_TRIG ~= 0 and e.fuel > 0 and m.forwardVel > 0 and capCheck then
            play_sound(SOUND_AIR_BOWSER_SPIT_FIRE, m.marioObj.header.gfx.cameraToObject)
            jerDoBoostParticles(m,
                30,
                3,
                math.random(-0x800, 0x800),
                math.random(20, 25),
                math.random(0, 30)
            )
            --set_mario_particle_flags(m, PARTICLE_FIRE, 0)
            if m.forwardVel < 73 then
                m.slideVelZ = m.vel.z * 1.1
                m.slideVelX = m.vel.x * 1.1
            end
            e.fuel = e.fuel - 1
            if m.controller.buttonPressed & B_BUTTON ~= 0 and e.fuel > fuelCost then
                e.gfxY = 0
                e.fuel = e.fuel - fuelCost
                return set_mario_action(m, ACT_BREAK_DOWN, 0)
            end
        elseif m.controller.buttonPressed & B_BUTTON ~= 0 and m.forwardVel >= 30 and m.actionTimer == 20 then
            -- integrate slide tricks directly into action
            local triAnimState = 0
            if e.combo < 7 then
                triAnimState = 1
            elseif e.combo < 19 then
                triAnimState = 2
            end
            m.actionArg = math.random(1, #trickTableGrind)
            m.actionTimer = 0
            spawn_triangle_break_particles(5, 139, 0.2, triAnimState);
            set_anim_to_frame(m, 0)
            play_character_sound(m, CHAR_SOUND_TRICK_1)
            jerComboAdd(m, e, 1, trickPoints["trick"], trickTableGrind[m.actionArg].name, 1, true)
        end

        if m.actionArg ~= 0 then
            smlua_anim_util_set_animation(m.marioObj, trickTableGrind[m.actionArg].anim)
        end

        m.actionTimer = math.clamp((m.actionTimer + 1), -1, 20)
    end
    -- firsties
    if m.action == ACT_WALL_KICK_AIR and (m.prevAction == ACT_AIR_HIT_WALL or m.prevAction == ACT_WALL_KICK_AIR) then
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_wallkick_firstie")
        if m.marioObj.header.gfx.animInfo.animFrame < 10 then
            set_mario_particle_flags(m, PARTICLE_SPARKLES, 0)
            if m.marioObj.header.gfx.animInfo.animFrame == 1 then
                jerComboAdd(m, e, 1, trickPoints["firstie"], "Firstie", 2, false)
            end
        end
    end
    -- ledge kick
    if m.action == ACT_LEDGE_GRAB then
        if e.perfectTimer < 3 and m.input & INPUT_B_PRESSED ~= 0 then
            set_mario_action(m, ACT_JUMP_KICK, 1)
            m.particleFlags = m.particleFlags | PARTICLE_VERTICAL_STAR
            m.vel.y = 25
            m.forwardVel = 45
            jerComboAdd(m, e, 1, trickPoints["sledgekick"], "Sledge-Kick", 2, false)
        end
        e.perfectTimer = e.perfectTimer + 1
    end
    -- air dash
    if (actionChecks[m.action] ~= nil and actionChecks[m.action].dash) and e.canDash and m.vel.y < 20 and m.input & INPUT_A_PRESSED ~= 0 and m.pos.y > m.floorHeight and capCheck then
        set_mario_action(m, ACT_DASH, 0)
        e.canDash = false
    end
    -- speedkick anim
    if m.action == ACT_JUMP_KICK and m.actionArg == 1 then
        smlua_anim_util_set_animation(m.marioObj, "jb_anim_speedkick")
        m.marioBodyState.handState = MARIO_HAND_OPEN
    end
    --wing cap
    if m.action == ACT_BOOST and m.flags & MARIO_WING_CAP ~= 0 and m.input & INPUT_B_PRESSED ~= 0 then
        m.action = ACT_FLYING
        e.gfxZ = 0x10000
    end
    if m.action == ACT_FLYING then
        e.gfxZ = math.lerp(e.gfxZ, 0, 0.1)
        m.marioObj.header.gfx.angle.z = m.marioObj.header.gfx.angle.z + e.gfxZ
    end
    -- tricks
    if (actionChecks[m.action] ~= nil and actionChecks[m.action].trick) and m.controller.buttonPressed & B_BUTTON ~= 0 and m.pos.y > (m.floorHeight + minTrickHeight) then
        set_mario_action(m, ACT_TRICK, math.random(0, #trickTable))
    end
    -- butt slide
    if m.action == ACT_BUTT_SLIDE and m.input & INPUT_Z_PRESSED ~= 0 then
        set_mario_action(m, ACT_SLIDE_KICK_SLIDE, 0)
    end
    -- special swimming
    if m.action == ACT_FLUTTER_KICK and m.marioObj.header.gfx.animInfo.animID == MARIO_ANIM_FLUTTERKICK then
        set_mario_particle_flags(m, PARTICLE_PLUNGE_BUBBLE, 0)
    end
    -- wooden posts
    local nearestWoodPost = obj_get_nearest_object_with_behavior_id(m.marioObj, id_bhvWoodenPost)
    if cur_obj_dist_to_nearest_object_with_behavior(get_behavior_from_id(id_bhvWoodenPost)) < 300 and (m.action == ACT_TRICK or (m.action == ACT_SLIDE_KICK_SLIDE and m.actionArg ~= 0 and m.actionTimer < 11)) and nearestWoodPost.oWoodenPostOffsetY > -190 then
        local crack = m.prevAction == ACT_BREAK_DOWN and m.forwardVel > 35
        m.interactObj = nearestWoodPost
        set_mario_action(m, ACT_SCREW_SPIN, crack and 1 or 0)
    end
    -- master cap
    if betterCoins and cur_obj_dist_to_nearest_object_with_behavior(get_behavior_from_id(id_bhvMasterCapBox)) < 400 and m.action == ACT_TRICK then
        local crack = m.prevAction == ACT_BREAK_DOWN and m.forwardVel > 35
        m.interactObj = obj_get_nearest_object_with_behavior_id(m.marioObj, id_bhvMasterCapBox)
        set_mario_action(m, ACT_FORCE_STOMP, crack and 1 or 0)
    end
    -- boost boots
    if m.flags & MARIO_METAL_CAP ~= 0 and (m.action == ACT_BREAK_DOWN or m.action == ACT_BOOST or (m.action == ACT_FORCE_STOMP and m.actionState == FORCE_STOMP_STATE_BOUNCE)) then
        local foot1 = {x = get_hand_foot_pos_x(m, 2), y = get_hand_foot_pos_y(m, 2), z = get_hand_foot_pos_z(m, 2)}
        local foot2 = {x = get_hand_foot_pos_x(m, 3), y = get_hand_foot_pos_y(m, 3), z = get_hand_foot_pos_z(m, 3)}
        local yOffset = 30
        spawn_non_sync_object(id_bhvCoinSparkles, E_MODEL_RED_FLAME, foot1.x, foot1.y - yOffset, foot1.z, nil)
        spawn_non_sync_object(id_bhvCoinSparkles, E_MODEL_RED_FLAME, foot2.x, foot2.y - yOffset, foot2.z, nil)
    end
    -- spinjump
    if m.action == ACT_SIDE_FLIP and m.actionArg == 73 then
        if m.marioObj.header.gfx.animInfo.animFrame == -1 then
            play_character_sound(m, CHAR_SOUND_SPINJUMP)
        end
        if m.actionTimer <= 12 then
            for i=0, m.actionTimer do
                if m.actionTimer % 3 == 0 then
                    play_sound_with_freq_scale(SOUND_ACTION_TWIRL, m.marioObj.header.gfx.cameraToObject, 1 + (i/12)*1.5)
                end
            end
        end

        e.gfxY = e.gfxY + 0x4000
        m.vel.y = m.vel.y + 1
        m.marioObj.header.gfx.angle.y = m.faceAngle.y + e.gfxY

        m.actionTimer = m.actionTimer + 1
    end
    -- after images
    if (m.forwardVel >= 80 or (m.action == ACT_FORCE_STOMP and m.vel.y > 50)) and m.flags & MARIO_VANISH_CAP == 0 then
        spawn_after_images(m, 2, 7, 200)
    end

    -- store shell
    if m.controller.buttonPressed & X_BUTTON ~= 0 and m.vel.y < -10 and m.pos.y > (m.floorHeight + 100) and e.hasShell
    and (m.action == ACT_JUMP
    or m.action == ACT_FREEFALL
    or m.action == ACT_WALL_KICK_AIR
    or m.action == ACT_SIDE_FLIP
    or m.action == ACT_BACKFLIP
    or m.action == ACT_TOP_OF_POLE_JUMP) then
        spawn_sync_object(id_bhvKoopaShell, E_MODEL_KOOPA_SHELL, m.pos.x, m.pos.y, m.pos.z, nil)
        e.shellZ = 0x25000
        e.hasShell = false
        e.shellHudTimer = shellHudTimerMax
    end

    -- hort
    if s.hortActive == 1 then
        if m.action ~= ACT_HORT then
            jerEndHort(m)
        else
            m.marioBodyState.modelState = m.marioBodyState.modelState & ~MODEL_STATE_METAL
        end
    end

    if m.playerIndex == 0 and not charSelect.is_menu_open() then -- hort cam!!!
        if m.action == ACT_HORT then
            local cameraOffset = 800
            local rate = 0.2
            local height = m.actionState == 1 and 250 or 150
            local hortCam = {
                pos = {
                    x = m.pos.x + (-cameraOffset * sins(m.faceAngle.y + e.hort.cameraYaw)),
                    y = m.pos.y + 400,
                    z = m.pos.z + (-cameraOffset * coss(m.faceAngle.y + e.hort.cameraYaw)),
                },
                focus = {
                    x = m.pos.x,
                    y = math.lerp(gLakituState.focus.y, m.pos.y + height, 0.4),
                    z = m.pos.z,
                },
                cameraYaw = 0,
            }
            if m.actionState == 0 then
                camera_freeze()
                e.hort.cameraYaw = 0
                approach_vec3f_asymptotic(gLakituState.pos, hortCam.pos, rate, rate, rate)
                approach_vec3f_asymptotic(gLakituState.focus, hortCam.focus, rate, rate, rate)
            else
                if m.controller.buttonDown & Y_BUTTON ~= 0
                --or charSelect.is_menu_open() 
                then
                    hortCam.cameraYaw = 0x8000
                end
                vec3f_copy(gLakituState.pos, hortCam.pos)
                vec3f_copy(gLakituState.focus, hortCam.focus)
                e.hort.cameraYaw = math.lerp(e.hort.cameraYaw, hortCam.cameraYaw, 0.3)
                --gLakituState.yaw = m.faceAngle.y
            end
            vec3f_copy(m.area.camera.pos, gLakituState.pos)
            vec3f_copy(gLakituState.curPos, gLakituState.pos)
            vec3f_copy(gLakituState.goalPos, gLakituState.pos)
            vec3f_copy(gLakituState.curFocus, gLakituState.focus)
            vec3f_copy(gLakituState.goalFocus, gLakituState.focus)
        else
            camera_unfreeze() -- char select menu fucks up camera for some reason
        end
    end
end

local function jb_game_update()
    local m = gMarioStates[0]
    audio_stream_set_volume(MUSIC_JB_HORT_LOOP, pause_check())
    audio_stream_set_volume(MUSIC_JB_HORT_END, pause_check())
    -- if audio_stream_get_position(MUSIC_JB_HORT_END) > (11025 * 2.915) then
    --     stop_cap_music()
    -- end
end

local function jb_set_action(m)
    local e = gJerStates[m.playerIndex]
    local s = gPlayerSyncTable[m.playerIndex]
    local capCheck = m.flags & MARIO_CAP_ON_HEAD ~= 0

    e.perfectTimer = 0
    e.gfxX = 0
    e.gfxY = 0
    e.gfxZ = 0
    if m.pos.y == m.floorHeight then
        e.canJernado = true
        e.canDash = true
        e.canBoost = true
    end

    if isKirby then return end

    -- jump height
    if m.action == ACT_JUMP then
        m.vel.y = m.vel.y + 10
    end
    -- slide kick
    if m.action == ACT_SLIDE_KICK then
        play_sound(SOUND_GENERAL_SWISH_WATER, m.marioObj.header.gfx.cameraToObject)
        if m.forwardVel > 45 then
            m.vel.y = m.vel.y + 20
        end
    end
    -- fix repeated firsties
    if m.action == ACT_WALL_KICK_AIR then
        m.marioObj.header.gfx.animInfo.animID = -1
    end
    -- speedkick
    if m.action == ACT_JUMP_KICK then
        if m.forwardVel > 45 then
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            m.actionArg = 1
            jerComboAdd(m, e, 1, trickPoints["speedkick"], "Speed-Kick", 2, false)
        end
    end
    -- jump anim
    if m.action == ACT_JUMP and m.forwardVel > 45 then
        m.actionArg = 73
    end
    -- slide kick tricks reset
    if m.prevAction == ACT_SLIDE_KICK_SLIDE and e.railTrick ~= -1 then
        e.railTrick = -1
        if m.action == ACT_FORWARD_ROLLOUT then
            set_mario_action(m, ACT_JUMP, 0)
        end
    end
    if m.action == ACT_SLIDE_KICK_SLIDE and m.prevAction == ACT_SLIDE_KICK then
        e.railTrick = -1
    end
    -- rail grind
    if (m.action == ACT_LEDGE_GRAB or m.action == ACT_LEDGE_CLIMB_DOWN) and m.floor.normal.y > 0.6 and (math.abs(math.s16(m.intendedYaw - m.faceAngle.y)) > railGrindRange or m.floor.normal.y < 0.9063078) and m.input & INPUT_NONZERO_ANALOG ~= 0 then
        return set_mario_action(m, ACT_RAIL_GRIND, 0)
    end
    -- spinjump
    if (m.action == ACT_JUMP or m.action == ACT_STEEP_JUMP or (m.action == ACT_SIDE_FLIP and m.actionArg ~= 73)) and e.spinInput ~= 0 then
        set_mario_action(m, ACT_SIDE_FLIP, 73)
        m.vel.y = 55
    end
    -- pole grind
    if m.action == ACT_GRAB_POLE_FAST then
        if m.prevAction == ACT_EVILSWAG_SHELL_JUMP then
            e.hasShell = true
            e.shellHudTimer = shellHudTimerMax
        end
        if m.controller.buttonDown & L_TRIG ~= 0 and e.fuel >= fuelCost and capCheck then
            return set_mario_action(m, ACT_POLE_GRIND, 0)
        end
    end
    -- shell stuff
    if m.action == ACT_RIDING_SHELL_JUMP then
        return set_mario_action(m, ACT_EVILSWAG_SHELL_JUMP, 0)
    elseif m.action == ACT_RIDING_SHELL_GROUND then
        return set_mario_action(m, ACT_EVILSWAG_SHELL_RIDE, 0)
    end

    -- hat
    if m.prevAction == ACT_HORT then
        jerSetHatState(m, JB_HAT_STATE_OFF)
    end
end

local function jb_before_set_action(m, act)
    local e = gJerStates[m.playerIndex]

    if act == ACT_DOUBLE_JUMP or act == ACT_TRIPLE_JUMP then
        return ACT_JUMP
    elseif act == ACT_CROUCH_SLIDE then
        return ACT_SLIDE_KICK
    -- flying fix; idk if this is necessary cuz of custom twirling
    elseif act == ACT_FLYING then
        m.marioObj.header.gfx.angle.y = m.faceAngle.y
    elseif act == ACT_SLIDE_KICK_SLIDE_STOP then
        if e.railTrick ~= -1 then
            return ACT_BRAKING_STOP
        end
    elseif m.action == ACT_SIDE_FLIP and m.actionArg == 73 and act == ACT_SIDE_FLIP_LAND then
        return ACT_FREEFALL_LAND
    -- Set vanilla attacks to tricks
    elseif ((act == ACT_DIVE and m.action & ACT_FLAG_AIR ~= 0)
        or (act == ACT_JUMP_KICK and (m.pos.y > m.floorHeight and m.action ~= ACT_LEDGE_GRAB))) then -- squishy gonna hate me for this one
        --if m.action & ACT_FLAG_AIR == 0 then
        --    local velTrade = math.max(m.forwardVel - 30, 0)*0.75
        --    m.forwardVel = m.forwardVel - velTrade
        --    m.vel.y = 50 + velTrade
        --end
        m.actionTimer = 0
        return set_mario_action(m, ACT_TRICK, math.random(0, #trickTable))
    end
end

local function jb_before_phys_step(m)
    -- faster swimming
    if m.action == ACT_FLUTTER_KICK and m.marioObj.header.gfx.animInfo.animID == MARIO_ANIM_FLUTTERKICK then
        mult = 3
        m.vel.x = m.vel.x * mult
        m.vel.y = m.vel.y * mult
        m.vel.z = m.vel.z * mult
    end
end

local function jb_on_interact(m, o, int)
    local e = gJerStates[m.playerIndex]
    local s = gPlayerSyncTable[m.playerIndex]
    if obj_has_behavior_id(o, id_bhvMetalCap) ~= 0 and m.playerIndex == 0 then
        if s.hortActive == 0 then
            s.hortActive = 1
            m.capTimer = 30 * 30
            m.health = 0x0880
            m.flags = m.flags & ~MARIO_CAP_IN_HAND
            m.flags = m.flags | MARIO_CAP_ON_HEAD
            audio_stream_play(MUSIC_JB_HORT_LOOP, false, pause_check())
            play_character_sound(m, CHAR_SOUND_GIDDY)
            set_mario_action(m, ACT_HORT, 0)
            m.actionTimer = -1
        end
        stop_cap_music()
        play_cap_music(0)
    end

    if s.hortActive == 1
    --and m.playerIndex == 0
    then
        if obj_has_behavior_id(o, id_bhvDoor) ~= 0
        or obj_has_behavior_id(o, id_bhvBowlingBall) ~= 0
        or obj_has_behavior_id(o, id_bhvPitBowlingBall) ~= 0
        or obj_has_behavior_id(o, id_bhvMessagePanel) ~= 0
        or obj_has_behavior_id(o, id_bhvBreakableBoxSmall) ~= 0
        then
            play_sound(SOUND_GENERAL_BREAK_BOX, m.marioObj.header.gfx.cameraToObject)
            spawn_triangle_break_particles(30, 138, 3, 4)
            o.oInteractStatus = o.oInteractStatus | INT_STATUS_WAS_ATTACKED
            obj_mark_for_deletion(o)
        end
        if obj_has_behavior_id(o, id_bhvBigBoulder) ~= 0
        or obj_has_behavior_id(o, id_bhvChainChomp) ~= 0
        then
            play_sound(SOUND_GENERAL_BREAK_BOX, m.marioObj.header.gfx.cameraToObject)
            spawn_triangle_break_particles(30, 138, 5, 4)
            spawn_mist_particles()
            o.oInteractStatus = o.oInteractStatus | INT_STATUS_WAS_ATTACKED
            obj_mark_for_deletion(o)
        end
        if obj_has_behavior_id(o, id_bhvBreakableBox) ~= 0 then
            o.oInteractStatus = INT_STATUS_INTERACTED | INT_STATUS_WAS_ATTACKED
        end
        if obj_has_behavior_id(o, id_bhvBobomb) ~= 0 and o.oAction ~= BOBOMB_ACT_LAUNCHED then
            o.oAction = BOBOMB_ACT_LAUNCHED
            o.oMoveAngleYaw = o.oMoveAngleYaw - 0x8000
            o.oVelY = 45
            o.oInteractStatus = o.oInteractStatus | INT_STATUS_WAS_ATTACKED
            play_sound(SOUND_ACTION_BOUNCE_OFF_OBJECT, m.marioObj.header.gfx.cameraToObject)
        end
        if obj_has_behavior_id(o, id_bhvMrI) ~= 0 then
            spawn_mist_particles_with_sound(SOUND_OBJ_MRI_DEATH)
            o.oInteractStatus = o.oInteractStatus | INT_STATUS_WAS_ATTACKED
            obj_mark_for_deletion(o)
        end
        if int == INTERACT_BULLY then
            o.oForwardVel = e.hort.speed + 30
            o.oVelY = 60
        end

        if o.oInteractStatus & INT_STATUS_WAS_ATTACKED ~= 0 and o.oIntangibleTimer ~= -1 then
            if m.playerIndex == 0 then
                m.capTimer = m.capTimer + 60
            end
            e.hort.slowpokes = e.hort.slowpokes + 1
            local hortTrickName = "Slowpoke x"..tostring(e.hort.slowpokes)
            if trickTableHort[e.hort.slowpokes] then
                hortTrickName = trickTableHort[e.hort.slowpokes]
                play_character_sound(m, CHAR_SOUND_YEEHAW)
            elseif e.hort.slowpokes > 30 then
                hortTrickName = "JOYRIDE OUTLAW x"..tostring(e.hort.slowpokes - 30)
            end
            jerComboAdd(m, e, 1, 10, hortTrickName, 0, false)
            set_mario_particle_flags(m, PARTICLE_VERTICAL_STAR, 0)
            audio_sample_play(jerHortHitSounds[math.random(#jerHortHitSounds)], m.pos, pause_check())
            local yell = math.random(8)
            if jerHortHitSpecialSounds[yell] then
                audio_sample_play(jerHortHitSpecialSounds[yell], m.pos, pause_check())
            end
            o.oIntangibleTimer = -1
        end
    end
end

local function jb_allow_interact(m, o, int)
    if (m.action == ACT_TRICK or (m.action == ACT_SLIDE_KICK_SLIDE and m.actionArg ~= 0 and m.actionTimer < 11)) and obj_get_force_stomp_func(o) then
        local crack = m.prevAction == ACT_BREAK_DOWN and m.forwardVel > 35
        m.interactObj = o
        set_mario_action(m, ACT_FORCE_STOMP, crack and 1 or 0)
        return false
    end
    if m.action == ACT_FORCE_STOMP then return false end
    if m.action == ACT_HORT then
        if int == INTERACT_POLE or int == INTERACT_TORNADO then
            return false
        end
    end
    if int == INTERACT_BULLY and (o.oAction == BULLY_ACT_LAVA_DEATH or o.oAction == BULLY_ACT_DEATH_PLANE_DEATH) then
        return false
    end
end

local function jb_death(m)
    jerEndHort(m)
end

local function jb_hazard(m, type)
    if m.flags & MARIO_METAL_CAP ~= 0 and type == SURFACE_BURNING then
        if m.forwardVel ~= 0 then
            spawn_non_sync_object(id_bhvKoopaShellFlame, E_MODEL_RED_FLAME, m.pos.x, m.floorHeight, m.pos.z, nil)
        end
        return false
    end
    if m.action == ACT_HORT then
        return false
    end
end

local function jb_hud()
    local m = gMarioStates[0]
    local e = gJerStates[0]
    if gNetworkPlayers[0].currActNum == 99 or gMarioStates[0].action == ACT_INTRO_CUTSCENE or obj_get_first_with_behavior_id(id_bhvActSelector) or _G.charSelect.is_menu_open() then return end

    gHudDisplay.flags = gHudDisplay.flags & ~HUD_DISPLAY_FLAGS_CAMERA_AND_POWER

    djui_hud_set_color(255, 255, 255, 255)
    djui_hud_set_resolution(RESOLUTION_DJUI)
    djui_hud_set_font(FONT_ALIASED)
    local width = djui_hud_get_screen_width()
    local height = djui_hud_get_screen_height()
    local halfW = width/2
    local halfH = height/2
    local eCol = network_player_get_override_palette_color(gNetworkPlayers[0], EMBLEM)
    local widescreenCheck = width/height > 1.5

    -- DEBUG HUD
    --djui_hud_print_text(("e.screwSpeed = "..tostring(e.screwSpeed)), 75, 175, 1)
    --djui_hud_print_text(("cameraFactor = "..tostring(((1000/dist_between_object_and_point(m.marioObj, gLakituState.pos.x, gLakituState.pos.y, gLakituState.pos.z)) * 0.3) + 0.2)), 75, 175, 1)

    local shellHudPosTarget = -160
    djui_hud_render_texture_tile(TEX_JB_SHELL, e.shellHudPos, height/2, 2, 4, 0, e.hasShell and 16 or 0, 32, 16)
    if e.shellHudTimer > 0 then
        e.shellHudTimer = e.shellHudTimer - 1
        shellHudPosTarget = 45
    end
    if is_game_paused() then
        shellHudPosTarget = 45
    end
    e.shellHudPos = math.lerp(e.shellHudPos, shellHudPosTarget, 0.2)

    local speedometerScale = widescreenCheck and 3 or 2
        djui_hud_render_texture_tile(TEX_JB_SPEEDOMETER_JER, width - speedometerScale * 128, height - speedometerScale * 128, speedometerScale, speedometerScale, 0, 0, 128, 128)

    djui_hud_set_color(eCol.r, eCol.g, eCol.b, 255)
        djui_hud_render_texture_tile(TEX_JB_SPEEDOMETER_JER, width - 71 * speedometerScale, height - speedometerScale * 128, speedometerScale*2, speedometerScale, 192, 0, 64, 128)
        djui_hud_set_font(FONT_RECOLOR_HUD)
    local kph = string.format("%.0f", math.abs(m.forwardVel))
        djui_hud_print_text(kph, width - (33 * speedometerScale) - (#kph * 12 * speedometerScale), height - 99 * speedometerScale, speedometerScale, speedometerScale)
        djui_hud_print_text("KPH", width - 68 * speedometerScale, height - 82 * speedometerScale, speedometerScale, speedometerScale)

    local odoWidth = 60
    djui_hud_set_color(255, 255, 255, 255)
        djui_hud_render_rect(
            width - (50 + (odoWidth/2)) * speedometerScale,
            height - 35 * speedometerScale,
            odoWidth * speedometerScale,
            11 * speedometerScale
        )
    djui_hud_set_color(0, 0, 0, 255)
    djui_hud_set_font(FONT_NORMAL)
    local odo = string.format("%.0f", e.highscore)
        djui_hud_print_text(
            odo,
            width - ((55 - (odoWidth/2)) * speedometerScale) - (#odo * 14 * speedometerScale/3),
            height - 35 * speedometerScale,
            speedometerScale/3,
            speedometerScale/3
        )


    djui_hud_set_color(255, 255, 255, 255)
    djui_hud_set_rotation(-0x3450 - (e.needleAngle * 280), 0.625, 0.15625)
        djui_hud_render_texture_tile(TEX_JB_SPEEDOMETER_JER, width - 70 * speedometerScale, height - 70 * speedometerScale, speedometerScale*4, speedometerScale, 128, 0, 32, 128)
    djui_hud_set_rotation(0, 0, 0)

    if m.flags & MARIO_CAP_ON_HEAD ~= 0 then
        local mult = 0
        local yDiff = widescreenCheck and 6 or 2
        local xPos = width - fuelMax*2 - 20
        local yPos = height - (widescreenCheck and 42 or 31)
        local xOff = 3
        local yOff = -2 * xOff
        djui_hud_set_color(0, 0, 0, 255)
            mult = widescreenCheck and 3 or 2
            djui_hud_render_rect(xPos - (xOff * mult), yPos - (xOff * mult) - yDiff, fuelMax*2 - (yOff * mult), 16 - (yOff * mult) + 2*yDiff)
        djui_hud_set_color(255, 255, 255, 255)
            mult = 1
            djui_hud_render_rect(xPos - (xOff * mult), yPos - (xOff * mult) - yDiff, fuelMax*2 - (yOff * mult), 16 - (yOff * mult) + 2*yDiff)
        djui_hud_set_color(0, 0, 0, 255)
            djui_hud_render_rect(xPos, yPos, fuelMax*2, 16)

        djui_hud_set_color((eCol.r/2)+128, (eCol.g/2)+128, (eCol.b/2)+128, 255)
            djui_hud_render_rect(xPos, yPos, e.fuel*2, 16)
        --djui_hud_set_color(eCol.r, eCol.g, eCol.b, 128)
            --djui_hud_render_texture(TEX_JB_METER_JER, xPos, yPos, e.fuel*2/8, 20/8)
        djui_hud_set_color(eCol.r, eCol.g, eCol.b, 255)
            djui_hud_render_texture(TEX_JB_METER_JER, xPos, yPos, e.fuelLerp/4, 2)
    end

    -- Combo HUD

    local randomOffsetX = not is_game_paused() and math.round(math.random(0-e.score, e.score)/20000) or 0
    local randomOffsetY = not is_game_paused() and math.round(math.random(0-e.score, e.score)/20000) or 0

    if e.comboOpacity > 0 then
        local opacity = ((e.comboOpacity/comboOpacityMax) * 255)
        --local opacity = 255
        djui_hud_set_font(FONT_CHARACTERISTIC)
        djui_hud_set_color(0, 0, 0, opacity)
            djui_hud_render_rect(halfW - 200 + randomOffsetX, height - 110 + randomOffsetY, 400, 10)
        djui_hud_set_color(255, 255, 255, opacity)
            djui_hud_render_rect(halfW - 200 + randomOffsetX, height - 110 + randomOffsetY, (e.comboTimer/comboTimerMax)*400, 10)
            e.trickName = string.upper(e.trickName)
        local tW, tH = djui_hud_measure_text(e.trickName)
            djui_hud_print_text(e.trickName, halfW - tW + randomOffsetX, height - 90 + randomOffsetY, 2)

        local comboLimit = math.clamp(e.combo, 0, 20)
        local comboCol = math.clamp((comboLimit)*12.75, 0, 255)

        --djui_hud_set_font(FONT_HUD)
        djui_hud_set_color(eCol.r, eCol.g, eCol.b, opacity)
        local scoreString = tostring(e.score)
        local tW, tH = djui_hud_measure_text(scoreString)
            djui_hud_print_text(scoreString, halfW - tW*2 + randomOffsetX, height - 185 + randomOffsetY, 4)
        --djui_hud_set_font(FONT_RECOLOR_HUD)
        if e.combo >= 100 then
            djui_hud_set_color(255, 0, 0, opacity)
        else
            djui_hud_set_color(comboCol, 255-comboCol, 255-(comboCol/2)+50, opacity)
        end
        djui_hud_print_text("x"..tostring(e.combo), halfW + 210 + randomOffsetX, height - 135 + randomOffsetY, 3)
        if comboPhrases[e.combo] ~= "" then
            local comboPhraseUse = ""
            if e.combo <= #comboPhrases then
                comboPhraseUse = comboPhrases[e.combo]
            elseif e.combo >= 100 then
                comboPhraseUse = "1000 YEARS OF BLOOD!!!"
            else
                comboPhraseUse = comboPhrases[#comboPhrases]
            end
            comboPhraseUse = string.upper(comboPhraseUse)
            local tW, tH = djui_hud_measure_text(comboPhraseUse)
            djui_hud_print_text(comboPhraseUse, halfW - tW*e.comboPhraseScale*0.5 - (e.comboPhraseScale - 2)*200 + randomOffsetX, height - 240 - (e.comboPhraseScale - 2)*80 + randomOffsetY, e.comboPhraseScale, e.comboPhraseScale)
        end
    end

    if e.highscoreScale > 0 then
        local HSalpha = e.highscoreScale <= 255 and e.highscoreScale or 255
        local HSfactor = e.highscoreScale <= 255 and HSalpha/255 or (math.sin(e.highscoreScale*0.5)*0.2 + 1)
        djui_hud_set_color(255, 255, 255, HSalpha)
        djui_hud_set_font(FONT_CHARACTERISTIC)
        local tW, tH = djui_hud_measure_text("NEW HIGHSCORE!")
        djui_hud_print_text("NEW HIGHSCORE!", halfW - tW*1.5, height - 200 - 48*HSfactor, 3, 3*HSfactor)
    end

    if m.action == ACT_HORT then
        local hortDurr = tostring(math.ceil(m.capTimer/30))
        djui_hud_set_color(255, 255, 255, 255)
        djui_hud_set_font(FONT_HUD)
        djui_hud_print_text(hortDurr, halfW - 12 - (24 * #hortDurr), 150, 4, 4)
    end

    local posOut = gVec3fZero()

    if (m.action == ACT_FORCE_STOMP or m.action == ACT_SCREW_SPIN) and m.actionArg == 1 then
        if m.actionTimer <= 5 then
            djui_hud_world_pos_to_screen_pos({x = m.pos.x, y = m.pos.y - 50, z = m.pos.z}, posOut)
            --djui_hud_set_color(0, 0, 0, 255)
            --djui_hud_render_rect(0, 0, width, height)
            set_shader_flag_value(SHADER_FLAG_SATURATION, 0)
            set_shader_flag_value(SHADER_FLAG_EXPOSURE, 0.25)
            set_shader_flag_value(SHADER_FLAG_CONTRAST, 10)
            set_shader_flag_enabled(SHADER_FLAG_SATURATION, true)
            set_shader_flag_enabled(SHADER_FLAG_EXPOSURE, true)
            set_shader_flag_enabled(SHADER_FLAG_CONTRAST, true)
            djui_hud_set_color(eCol.r, eCol.g, eCol.b, 255)
                djui_hud_render_texture(TEX_JB_IMPACT_FRAME, posOut.x - 384, posOut.y - 384, 1.5, 1.5)
        else
            set_shader_flag_enabled(SHADER_FLAG_SATURATION, false)
            set_shader_flag_enabled(SHADER_FLAG_EXPOSURE, false)
            set_shader_flag_enabled(SHADER_FLAG_CONTRAST, false)
        end
    end

    -- hud calcs
    if e.comboTimer > 0 then
        e.comboOpacity = comboOpacityMax
        if m.pos.y == m.floorHeight and not comboPreserveActions[m.action] and not is_game_paused() then
            e.comboTimer = e.comboTimer - 1
        end
        if m.action == ACT_WATER_PLUNGE or m.action == ACT_WATER_IDLE then
            e.comboTimer = 0
        end
    else
        if e.comboOpacity > 0 then
            e.comboOpacity = e.comboOpacity - 1
        elseif e.comboOpacity == 0 then
            if e.score > e.highscore then
                e.highscore = e.score
                e.highscoreScale = -1
            end
            e.combo = 0
            e.score = 0
        end
    end
    if e.highscoreScale ~= 0 then
        if e.highscoreScale == -1 then
            if m.playerIndex == 0 and not charSelect.is_menu_open() then --and m.action ~= ACT_EXIT_LAND_SAVE_DIALOG then
                play_music(1, SEQ_EVENT_HIGH_SCORE, 5)
            end
            e.highscoreScale = 300
        elseif e.highscoreScale < 1 then
            e.highscoreScale = 0
        elseif e.highscoreScale < 256 then
            e.highscoreScale = math.lerp(e.highscoreScale, 0, 0.2)
        else
            e.highscoreScale = e.highscoreScale - 1
        end
    end
    e.comboPhraseScale = math.lerp(e.comboPhraseScale, 2, 0.2)
    e.needleAngle = math.clamp(math.lerp(e.needleAngle, math.abs(m.forwardVel), 0.2), 0, 110)
    if e.needleAngle > 100 then
        e.needleAngle = e.needleAngle - 5
    end
end

_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_MARIO_UPDATE, jb_update)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_UPDATE, jb_game_update)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ON_SET_MARIO_ACTION, jb_set_action)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_BEFORE_SET_MARIO_ACTION, jb_before_set_action)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_BEFORE_PHYS_STEP, jb_before_phys_step)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ON_INTERACT, jb_on_interact)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ALLOW_INTERACT, jb_allow_interact)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ON_DEATH, jb_death)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ALLOW_HAZARD_SURFACE, jb_hazard)
_G.charSelect.character_hook_moveset(CT_JB_JER, HOOK_ON_HUD_RENDER_BEHIND, jb_hud)


local function save_highscore()
    local m = gMarioStates[0]
    local e = gJerStates[0]
    --if charSelect.character_get_current_number() ~= CT_JB_JER then return end

    if e.highscoreScale == 300 then
        return mod_storage_save_integer("highscore", e.highscore)
    end
    if e.shellHudTimer == shellHudTimerMax - 1 then
        return mod_storage_save_bool("hasShell", e.hasShell)
    end
end
hook_event(HOOK_UPDATE, save_highscore)

charSelect.hook_on_character_change(function()
    local m = gMarioStates[0]
    local e = gJerStates[m.playerIndex]
    e.shellHudTimer = shellHudTimerMax
    jerEndHort(m)
end)

local function mod_compatibility()
    -- Look for Better Coins
    for _,mods in pairs(gActiveMods) do
        if mods.name == "Better Coins" then
            betterCoins = true
        end
    end

    -- Add Kirby Copy
    if kirbyDeluxe then
        local KIRBY_COPY_JER = kirbyDeluxe.allocate_kirby_copy()

        local function jb_kirby_update(m)
            isKirby = true
            jb_update(m)
            isKirby = false
        end

        local function jb_kirby_set_action(m)
            isKirby = true
            jb_set_action(m)
            isKirby = false
        end

        kirbyDeluxe.hook_kirby_copy(KIRBY_COPY_JER, HOOK_MARIO_UPDATE, jb_kirby_update)
        kirbyDeluxe.hook_kirby_copy(KIRBY_COPY_JER, HOOK_ON_SET_MARIO_ACTION, jb_kirby_set_action)
    end
end
hook_event(HOOK_ON_MODS_LOADED, mod_compatibility)
