--- Run with: lua5.4 tests/admin_sync_spec.lua

local scriptDir = arg[0]:match('(.*/)') or './'
local ROOT = scriptDir .. '..'

local handlers = {}
local isAceAdmin = false
local syncCalls = 0

Obelisk = {
    onClient = function(eventName, callback)
        handlers[eventName] = callback
    end,
    sync = function()
        syncCalls = syncCalls + 1
        return true
    end,
}

IsPlayerAceAllowed = function(source, ace)
    return source == 8 and ace == 'admin' and isAceAdmin
end

dofile(ROOT .. '/server/sync.lua')

local tests, failures, passed = {}, {}, 0
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end
local function eq(actual, expected, message)
    if actual ~= expected then
        error(string.format('%s\n  expected: %s\n  actual: %s', message or 'assertion failed', tostring(expected), tostring(actual)), 2)
    end
end

local function makePlayer(source)
    local replies = {}
    return {
        getSource = function() return source end,
        emit = function(_, eventName, payload)
            replies[#replies + 1] = { event = eventName, payload = payload }
        end,
    }, replies
end

test('rejects unauthorized refresh without calling Obelisk.sync', function()
    isAceAdmin = false
    syncCalls = 0
    local player, replies = makePlayer(8)

    handlers['admin:server:sync-refresh'](player, {})

    eq(syncCalls, 0)
    eq(replies[1].event, 'admin:client:sync-reply')
    eq(replies[1].payload.ok, false)
    eq(replies[1].payload.message, 'Not authorized.')
end)

test('authorized refresh reports a successful sync', function()
    isAceAdmin = true
    syncCalls = 0
    local player, replies = makePlayer(8)

    handlers['admin:server:sync-refresh'](player, {})

    eq(syncCalls, 1)
    eq(replies[1].payload.ok, true)
    eq(replies[1].payload.message, 'Server data refreshed.')
end)

test('failed sync reports failure without exposing the database error', function()
    Obelisk.sync = function()
        return false, 'relationship query failed after candidate load'
    end
    local player, replies = makePlayer(8)

    handlers['admin:server:sync-refresh'](player, {})

    eq(replies[1].payload.ok, false)
    eq(replies[1].payload.message, 'Refresh failed. Existing server state was kept.')
    eq(replies[1].payload.message:find('relationship query', 1, true), nil)
end)

test('missing framework sync reports a safe failure', function()
    Obelisk.sync = nil
    local player, replies = makePlayer(8)

    handlers['admin:server:sync-refresh'](player, {})

    eq(replies[1].payload.ok, false)
    eq(replies[1].payload.message, 'Server synchronization is unavailable.')
end)

test('sync exceptions return a failure reply instead of leaving the UI pending', function()
    Obelisk.sync = function() error('database credentials') end
    local player, replies = makePlayer(8)

    handlers['admin:server:sync-refresh'](player, {})

    eq(replies[1].payload.ok, false)
    eq(replies[1].payload.message, 'Refresh failed. Existing server state was kept.')
    eq(replies[1].payload.message:find('credentials', 1, true), nil)
end)

test('NUI refresh request and server reply use the registered relays', function()
    local webHandlers, serverListeners, serverEvents, nuiMessages = {}, {}, {}, {}
    WebView = {
        on = function(eventName, callback) webHandlers[eventName] = callback end,
    }
    Obelisk.onServer = function(eventName, callback) serverListeners[eventName] = callback end
    Obelisk.emitServer = function(eventName, payload)
        serverEvents[#serverEvents + 1] = { event = eventName, payload = payload }
    end
    SendNUIMessage = function(message) nuiMessages[#nuiMessages + 1] = message end

    dofile(ROOT .. '/client/main.lua')
    webHandlers['admin:client:sync-refresh']({})
    eq(serverEvents[1].event, 'admin:server:sync-refresh')

    serverListeners['admin:client:sync-reply']({ ok = true, message = 'Server data refreshed.' })
    eq(nuiMessages[1].eventname, 'admin:client:sync-reply')
    eq(nuiMessages[1].args[1].ok, true)
end)

print('Running admin sync unit tests\n')
for _, item in ipairs(tests) do
    local ok, err = pcall(item.fn)
    if ok then
        passed = passed + 1
        print('  ok   - ' .. item.name)
    else
        failures[#failures + 1] = item.name
        print('  FAIL - ' .. item.name)
        print('         ' .. tostring(err):gsub('\n', '\n         '))
    end
end

print(string.format('\n%d passed, %d failed', passed, #failures))
os.exit(#failures == 0 and 0 or 1)
