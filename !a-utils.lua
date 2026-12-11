TEX_JB_IMPACT_FRAME       = get_texture_info('jb_impact_frame')
TEX_JB_SPEEDOMETER_JER    = get_texture_info('jb_speedometer_jer')
TEX_JB_METER_JER          = get_texture_info('jb_meter')
TEX_JB_SHELL              = get_texture_info('jb_shell')

MUSIC_JB_MENU     = audio_stream_load('jb_menu_theme.ogg')
MUSIC_JB_METAL    = audio_stream_load("jb_music_metal.ogg")
MUSIC_JB_VANISH   = audio_stream_load("jb_music_vanish.ogg")
MUSIC_JB_WING     = audio_stream_load("jb_music_wing.ogg")
MUSIC_JB_SHELL    = audio_stream_load("jb_music_shell.ogg")
BITRATE = 22050

local jerCapThemes = {
    [0] = {stream = MUSIC_JB_METAL,     start = BITRATE * 1.684, finish = BITRATE * 48.021},
    [1] = {stream = MUSIC_JB_VANISH,    start = BITRATE * 1.684, finish = BITRATE * 48.021},
    [2] = {stream = MUSIC_JB_SHELL,     start = BITRATE * 1.684, finish = BITRATE * 48.021},
    [3] = {stream = MUSIC_JB_WING,      start = BITRATE * 1.840, finish = BITRATE * 52.752},
}
for i = 0, #jerCapThemes - 1 do
    audio_stream_set_loop_points(jerCapThemes[i].stream, jerCapThemes[i].start, jerCapThemes[i].finish)
    audio_stream_set_looping(jerCapThemes[i].stream, true)
end

MUSIC_JB_HORT_LOOP        = audio_stream_load("jb_music_hort_loop.ogg")
MUSIC_JB_HORT_END         = audio_stream_load("jb_music_hort_end.ogg")
audio_stream_set_looping(MUSIC_JB_HORT_LOOP, true)
audio_stream_set_loop_points(MUSIC_JB_HORT_LOOP, 11025 * 35.283, 11025 * 95.050)

SOUND_JB_TRICK          = audio_sample_load("jb_sound_trick.ogg")
SOUND_JB_PARRY          = audio_sample_load("jb_sound_parry.ogg")
SOUND_JB_BAP            = audio_stream_load("jb_sound_bap.ogg")
SOUND_JB_CROWD          = audio_stream_load("jb_sound_crowd.ogg")
SOUND_JB_ENEMY_DOWN_1   = audio_sample_load("jb_sound_enemy_down_1.ogg")
SOUND_JB_ENEMY_DOWN_2   = audio_sample_load("jb_sound_enemy_down_2.ogg")
SOUND_JB_GUNSHOT_1      = audio_sample_load("jb_sound_gunshot1.ogg")
SOUND_JB_GUNSHOT_2      = audio_sample_load("jb_sound_gunshot2.ogg")
SOUND_JB_GUNSHOT_3      = audio_sample_load("jb_sound_gunshot3.ogg")
SOUND_JB_GUNSHOT_4      = audio_sample_load("jb_sound_gunshot4.ogg")
SOUND_JB_GUNSHOT_5      = audio_sample_load("jb_sound_gunshot5.ogg")
SOUND_JB_GUNSHOT_6      = audio_sample_load("jb_sound_gunshot6.ogg")
SOUND_JB_GUNSHOT_7      = audio_sample_load("jb_sound_gunshot7.ogg")
SOUND_JB_GUNSHOT_8      = audio_sample_load("jb_sound_gunshot8.ogg")
SOUND_JB_HORT_GALLOP    = audio_stream_load("jb_sound_gallop.ogg")
audio_stream_set_volume_channel(SOUND_JB_BAP, MOD_AUDIO_CHANNEL_SFX)
audio_stream_set_volume_channel(SOUND_JB_CROWD, MOD_AUDIO_CHANNEL_SFX)
audio_stream_set_volume_channel(SOUND_JB_HORT_GALLOP, MOD_AUDIO_CHANNEL_SFX)

jerHortHitSounds = {
    SOUND_JB_GUNSHOT_1,
    SOUND_JB_GUNSHOT_2,
    SOUND_JB_GUNSHOT_3,
    SOUND_JB_GUNSHOT_4,
    SOUND_JB_GUNSHOT_5,
    SOUND_JB_GUNSHOT_6,
    SOUND_JB_GUNSHOT_7,
    SOUND_JB_GUNSHOT_8,
}
jerHortHitSpecialSounds = {
    SOUND_JB_ENEMY_DOWN_1,
    SOUND_JB_ENEMY_DOWN_2,
}

CHAR_SOUND_TRICK_1  = CHAR_SOUND_MAX + 1
CHAR_SOUND_TRICK_2  = CHAR_SOUND_MAX + 2
CHAR_SOUND_YEEHAW   = CHAR_SOUND_MAX + 3
CHAR_SOUND_SPINJUMP = CHAR_SOUND_MAX + 4
CHAR_SOUND_GIDDY    = CHAR_SOUND_MAX + 5

JB_HAT_STATE_OFF  = 0
JB_HAT_STATE_HEAD = 1
JB_HAT_STATE_HAND = 2

fuelMax = 0

function pause_check()
    local m = gMarioStates[0]
    if is_game_paused() or _G.charSelect.is_menu_open() then
        return 0
    elseif m.action == ACT_START_SLEEPING or m.action == ACT_SLEEPING or m.actionTimer < 80 and
        (m.action == ACT_STAR_DANCE_EXIT or m.action == ACT_STAR_DANCE_NO_EXIT or m.action == ACT_STAR_DANCE_WATER) then
        return 0.2
    else
        return 1
    end
end