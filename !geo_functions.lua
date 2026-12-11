if not _G.charSelectExists then return end

---@param node GraphNode
---@param matStackIndex integer
function jer_boosted_hort_switch(node, matStackIndex)
    local asSwitchNode = cast_graph_node(node)
    local m = geo_get_mario_state()
    local s = gPlayerSyncTable[m.playerIndex]
    local toNode = 0
    if s.hortActive == 1 then
        toNode = 1
    else
        toNode = 0
    end
    asSwitchNode.selectedCase = toNode
end

---@param node GraphNode
---@param matStackIndex integer
function jer_boosted_hat_switch(node, matStackIndex)
    local asSwitchNode = cast_graph_node(node)
    local m = geo_get_mario_state()
    local s = gPlayerSyncTable[m.playerIndex]
    local toNode = 0
    if asSwitchNode.parameter == 0 then
        if s.jerHatState == JB_HAT_STATE_HEAD then
            toNode = 1
        else
            toNode = 0
        end
    elseif asSwitchNode.parameter == 1 then
        if s.jerHatState == JB_HAT_STATE_HAND then
            toNode = 1
        else
            toNode = 0
        end
    end
    asSwitchNode.selectedCase = toNode
end