--- Admin-only refresh of framework state loaded from external SQL changes.
local function isAdmin(player)
    local source = player:getSource()
    return source == 0 or IsPlayerAceAllowed(source, 'admin')
end

local function reply(player, ok, message)
    player:emit('admin:client:sync-reply', { ok = ok, message = message })
end

Obelisk.onClient('admin:server:sync-refresh', function(player)
    if not isAdmin(player) then
        reply(player, false, 'Not authorized.')
        return
    end

    if type(Obelisk.sync) ~= 'function' then
        print('[oblsk_admin] Server synchronization is unavailable in this framework version.')
        reply(player, false, 'Server synchronization is unavailable.')
        return
    end

    local called, synced, reason = pcall(Obelisk.sync)
    if not called then
        reason = synced
        synced = false
    end

    if synced ~= true then
        print('[oblsk_admin] Server synchronization failed: ' .. tostring(reason))
        reply(player, false, 'Refresh failed. Existing server state was kept.')
        return
    end

    reply(player, true, 'Server data refreshed.')
end)
