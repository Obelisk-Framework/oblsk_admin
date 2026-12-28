local scriptDir = arg[0]:match('(.*/)') or './'

local handler
ActionService = {
    register = function(actionId, actionHandler)
        if actionId == 'admin:server:toggle-panel' then handler = actionHandler end
    end,
}
AdminConfig = { keybind = 'F10' }
local aceAllowed = false
IsPlayerAceAllowed = function(source, ace)
    return source == 12 and ace == 'admin' and aceAllowed
end

dofile(scriptDir .. '../server/actions/ToggleAdminPanel.lua')

local emitted = 0
local player = {
    getSource = function() return 12 end,
    emit = function() emitted = emitted + 1 end,
}

local function eq(actual, expected)
    assert(actual == expected, ('expected %s, got %s'):format(tostring(expected), tostring(actual)))
end

handler(player, {})
eq(emitted, 0)

aceAllowed = true
handler(player, {})
eq(emitted, 1)

local console = {
    getSource = function() return 0 end,
    emit = function() emitted = emitted + 1 end,
}
handler(console, {})
eq(emitted, 2)

print('Admin toggle panel authorization: 3 checks passed')
