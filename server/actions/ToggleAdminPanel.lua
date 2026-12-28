--- Toggle Admin Panel Action - opens/closes the staff panel.
local function isAdmin(player)
    local source = player:getSource()
    return source == 0 or IsPlayerAceAllowed(source, 'admin')
end

ActionService.register('admin:server:toggle-panel', function(player, data)
    if not isAdmin(player) then return end
    player:emit('admin:client:toggle-panel')
end, { label = 'Toggle admin panel', default_key = AdminConfig.keybind })
