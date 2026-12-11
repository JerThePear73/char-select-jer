if not _G.charSelectExists then return end

charSelect.character_add_moveset_tutorial(CT_JB_JER, "Dash", "Dash by pressing A in the air", ACT_DASH)
charSelect.character_add_moveset_tutorial(CT_JB_JER, "Trick", "Press B while airborne to perform a trick", ACT_TRICK)
charSelect.character_add_moveset_tutorial(CT_JB_JER, "Fuel Building", "Perform tricks to fuel your Boost Meter\nComboing tricks gives you more fuel", function()
    local e = gJerStates[0]
    if e.fuel >= fuelMax then
        return true
    end
end)
local boostTime = 150
charSelect.character_add_moveset_tutorial(CT_JB_JER, "Boost", function ()
        return "Boost by pressing L for "..tostring(math.ceil(boostTime/3)/10).." Seconds" 
    end,
    function ()
        if boostTime > 0 and gMarioStates[0].action == ACT_BOOST then
            boostTime = boostTime - 1
        end
        return boostTime <= 0
    end)
charSelect.character_add_moveset_tutorial(CT_JB_JER, "Slide Kick", "Press Z while running to Slide Kick", ACT_SLIDE_KICK)
charSelect.character_add_moveset_tutorial(CT_JB_JER, "Breakdown", "Boost and Trick while performing a Slide Kick\nto break it down!", ACT_BREAK_DOWN)