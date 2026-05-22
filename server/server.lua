local webHookLink = '' -- Discord WebHook Link (fallback)
local webHookName = 'Muhaddil Insurance Logs' -- Name of the WebHook
local webHookLogo = 'https://github.com/Muhaddil/RSSWikiPageCreator/blob/main/public/assets/other/MuhaddilOG.png?raw=true' -- Logo of the WebHook bot

local ESXVer = Config.ESXVer
local FrameWork = nil

-- Framework Detection
if Config.FrameWork == "auto" then
    if GetResourceState('es_extended') == 'started' then
        if ESXVer == 'new' then
            ESX = exports['es_extended']:getSharedObject()
            FrameWork = 'esx'
        else
            ESX = nil
            while ESX == nil do
                TriggerEvent('esx:getSharedObject', function(obj) ESX = obj end)
                Citizen.Wait(0)
            end
        end
    elseif GetResourceState('qb-core') == 'started' then
        QBCore = exports['qb-core']:GetCoreObject()
        FrameWork = 'qb'
    end
elseif Config.FrameWork == "esx" and GetResourceState('es_extended') == 'started' then
    if ESXVer == 'new' then
        ESX = exports['es_extended']:getSharedObject()
        FrameWork = 'esx'
    else
        ESX = nil
        while ESX == nil do
            TriggerEvent('esx:getSharedObject', function(obj) ESX = obj end)
            Citizen.Wait(0)
        end
    end
elseif Config.FrameWork == "qb" and GetResourceState('qb-core') == 'started' then
    QBCore = exports['qb-core']:GetCoreObject()
    FrameWork = 'qb'
else
    print('=== NO SUPPORTED FRAMEWORK FOUND ===')
end

local function discordWebHookSender(name, fields, color, channel)
    local link = (channel and Config.WebhookChannels[channel] and Config.WebhookChannels[channel] ~= '')
        and Config.WebhookChannels[channel]
        or webHookLink
    if not link or link == '' then return end

    -- Color map
    local colors = {
        purchase = 3066993,  -- green
        revoke   = 15158332, -- red
        grant    = 3447003,  -- blue
        expired  = 10197915, -- grey
    }

    local embed = {
        title       = name,
        color       = colors[channel] or color or 0,
        fields      = fields,
        footer      = {
            text     = '🏥 Medical Insurance  •  ' .. os.date('%d/%m/%Y  %H:%M:%S'),
            icon_url = Config.WebhookAvatarUrl or '',
        },
        timestamp   = os.date('!%Y-%m-%dT%H:%M:%SZ'),
    }

    PerformHttpRequest(link, function() end, 'POST',
        json.encode({
            username   = Config.WebhookUsername or 'Medical Insurance',
            avatar_url = Config.WebhookAvatarUrl or '',
            embeds     = { embed },
        }),
        { ['Content-Type'] = 'application/json' }
    )
end

local function tryPay(xPlayer, accountType, price)
    local hasEnoughMoney = false
    local currentMoney = 0
    local success = false
    local accounts = {}

    if accountType == "bank" then
        accounts = { "bank", "cash" } -- priority bank, fallback cash
    else
        accounts = { "cash", "bank" } -- priority cash, fallback bank
    end

    for _, acc in ipairs(accounts) do
        if FrameWork == "esx" then
            if acc == "bank" then
                currentMoney = xPlayer.getAccount('bank').money
                if currentMoney >= price then
                    xPlayer.removeAccountMoney('bank', price)
                    TriggerEvent('esx_addonaccount:getSharedAccount', 'society_ambulance', function(account)
                        account.addMoney(price)
                    end)
                    success = true
                    break
                end
            else -- cash
                currentMoney = xPlayer.getMoney()
                if currentMoney >= price then
                    xPlayer.removeMoney(price)
                    TriggerEvent('esx_addonaccount:getSharedAccount', 'society_ambulance', function(account)
                        account.addMoney(price)
                    end)
                    success = true
                    break
                end
            end
        elseif FrameWork == "qb" then
            if acc == "bank" then
                currentMoney = xPlayer.PlayerData.money["bank"]
                if currentMoney >= price then
                    xPlayer.Functions.RemoveMoney('bank', price, 'Insurance-Purchase')
                    exports['qb-management']:AddMoney("ambulance", price)
                    success = true
                    break
                end
            else -- cash
                currentMoney = xPlayer.PlayerData.money["cash"]
                if currentMoney >= price then
                    xPlayer.Functions.RemoveMoney('cash', price, 'Insurance-Purchase')
                    exports['qb-management']:AddMoney("ambulance", price)
                    success = true
                    break
                end
            end
        end
    end

    return success, currentMoney
end

-- Purchase cooldown tracker: [identifier] = timestamp
local purchaseCooldowns = {}

-- Give physical insurance card item to player
local function giveInsuranceItem(playerId, insuranceType, expiration)
    if not Config.GivePhysicalCard then return end

    local metadata = {
        type       = insuranceType,
        expiration = expiration,
        issued     = os.time(),
    }

    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(playerId)
        if not xPlayer then return end
        if GetResourceState('ox_inventory') == 'started' then
            exports.ox_inventory:AddItem(playerId, Config.InsuranceCardItem, 1, metadata)
        else
            xPlayer.addInventoryItem(Config.InsuranceCardItem, 1)
        end
    elseif FrameWork == "qb" then
        local player = QBCore.Functions.GetPlayer(playerId)
        if not player then return end
        if GetResourceState('ox_inventory') == 'started' then
            exports.ox_inventory:AddItem(playerId, Config.InsuranceCardItem, 1, metadata)
        else
            player.Functions.AddItem(Config.InsuranceCardItem, 1, false, metadata)
            TriggerClientEvent('inventory:client:ItemBox', playerId, QBCore.Shared.Items[Config.InsuranceCardItem], 'add')
        end
    end
end

-- Remove physical insurance card from player inventory
local function removeInsuranceItem(playerId)
    if not Config.GivePhysicalCard then return end

    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(playerId)
        if not xPlayer then return end
        if GetResourceState('ox_inventory') == 'started' then
            exports.ox_inventory:RemoveItem(playerId, Config.InsuranceCardItem, 1)
        else
            xPlayer.removeInventoryItem(Config.InsuranceCardItem, 1)
        end
    elseif FrameWork == "qb" then
        local player = QBCore.Functions.GetPlayer(playerId)
        if not player then return end
        if GetResourceState('ox_inventory') == 'started' then
            exports.ox_inventory:RemoveItem(playerId, Config.InsuranceCardItem, 1)
        else
            player.Functions.RemoveItem(Config.InsuranceCardItem, 1)
            TriggerClientEvent('inventory:client:ItemBox', playerId, QBCore.Shared.Items[Config.InsuranceCardItem], 'remove')
        end
    end
end

-- Remove insurance card from ALL online players (used during scheduled cleanup)
local function removeInsuranceItemByIdentifier(identifier)
    if not Config.GivePhysicalCard then return end

    -- Find the online player with this identifier
    local playerId = nil
    if FrameWork == "esx" then
        local players = ESX.GetPlayers()
        for _, id in ipairs(players) do
            local xPlayer = ESX.GetPlayerFromId(id)
            if xPlayer and xPlayer.identifier == identifier then
                playerId = id
                break
            end
        end
    elseif FrameWork == "qb" then
        local players = QBCore.Functions.GetPlayers()
        for _, id in ipairs(players) do
            local player = QBCore.Functions.GetPlayer(id)
            if player and player.PlayerData.citizenid == identifier then
                playerId = id
                break
            end
        end
    end

    if playerId then
        removeInsuranceItem(playerId)
    end
end

RegisterServerEvent('muhaddil_insurances:insurance:buy')
AddEventHandler('muhaddil_insurances:insurance:buy', function(data, accountType, targetPlayerId)
    local source = source
    local identifier = nil
    local xPlayer = nil
    local hasEnoughMoney = false
    local playerName = "Unknown"
    local currentMoney = 0
    local type = data.type
    -- Server-side price validation: use Config prices for known types to prevent cheating
    local configType = Config.InsuranceTypes[type]
    local duration, price
    if configType then
        duration = configType.duration
        price = configType.price
    else
        duration = tonumber(data.duration) or 0
        price = tonumber(data.price) or 0
    end
    if duration <= 0 or price <= 0 then
        local playerId = targetPlayerId or source
        TriggerClientEvent('muhaddil_insurances:Notify', playerId, 'Insurance',
            'Invalid insurance type or pricing.', 5000, 'error')
        return
    end
    local expiration = os.time() + (duration * 24 * 60 * 60)

    local playerId = targetPlayerId or source

    if FrameWork == "esx" then
        xPlayer = ESX.GetPlayerFromId(playerId)
        identifier = xPlayer.identifier
        playerName = xPlayer.getName() or xPlayer.getIdentifier()
    elseif FrameWork == "qb" then
        xPlayer = QBCore.Functions.GetPlayer(playerId)
        identifier = xPlayer.PlayerData.citizenid
        playerName = (xPlayer.PlayerData.charinfo.firstname and xPlayer.PlayerData.charinfo.lastname) and
            xPlayer.PlayerData.charinfo.firstname .. " " .. xPlayer.PlayerData.charinfo.lastname or
            xPlayer.PlayerData.citizenid
    end

    -- Cooldown check
    if Config.PurchaseCooldown and Config.PurchaseCooldown > 0 then
        local lastPurchase = purchaseCooldowns[identifier]
        if lastPurchase and (os.time() - lastPurchase) < Config.PurchaseCooldown then
            local remaining = Config.PurchaseCooldown - (os.time() - lastPurchase)
            TriggerClientEvent('muhaddil_insurances:Notify', playerId, 'Insurance',
                'Please wait ' .. remaining .. ' seconds before purchasing again.', 5000, 'error')
            return
        end
    end

    hasEnoughMoney, currentMoney = tryPay(xPlayer, accountType, price)

    if hasEnoughMoney then
        MySQL.Async.execute(
            'INSERT INTO user_insurances (identifier, type, expiration, purchased_at) VALUES (@identifier, @type, @expiration, @purchased_at) ON DUPLICATE KEY UPDATE type = @type, expiration = @expiration, purchased_at = @purchased_at',
            {
                ['@identifier'] = identifier,
                ['@type'] = type,
                ['@expiration'] = expiration,
                ['@purchased_at'] = os.time()
            }, function(rowsChanged)
                if rowsChanged > 0 then
                    purchaseCooldowns[identifier] = os.time()
                    local successMessage = "Player **" .. playerName .. "** (ID: " .. playerId .. ") has purchased a **" .. type .. "** insurance for **" .. duration .. "** days. Price: $" .. price

                    TriggerClientEvent('muhaddil_insurances:Notify', playerId, 'Insurance',
                        'You have purchased insurance: ' .. type .. ' for ' .. duration .. ' days', 5000, 'success')

                    -- Fetch full player data and send insurance card to the buyer
                    local cardData = { name = playerName, dob = '—', gender = '—' }

                    if FrameWork == "esx" then
                        local result = MySQL.Sync.fetchAll(
                            'SELECT firstname, lastname, dateofbirth, sex FROM `users` WHERE identifier = @identifier',
                            { ['@identifier'] = identifier }
                        )
                        if result and result[1] then
                            local row = result[1]
                            cardData.name   = (row.firstname or '') .. ' ' .. (row.lastname or '')
                            cardData.dob    = row.dateofbirth or '—'
                            cardData.gender = (row.sex == 'm' or row.sex == 'male') and 'Male' or
                                              (row.sex == 'f' or row.sex == 'female') and 'Female' or
                                              (row.sex or '—')
                        end
                    elseif FrameWork == "qb" then
                        local qPlayer = QBCore.Functions.GetPlayer(playerId)
                        if qPlayer then
                            local ci = qPlayer.PlayerData.charinfo
                            cardData.name   = (ci.firstname or '') .. ' ' .. (ci.lastname or '')
                            cardData.dob    = ci.birthdate or '—'
                            cardData.gender = (ci.gender == 0) and 'Male' or
                                              (ci.gender == 1) and 'Female' or '—'
                        end
                    end

                    cardData.insuranceType = (Config.InsuranceTypes[type] and Config.InsuranceTypes[type].label) or type
                    cardData.startDate     = os.time()
                    cardData.endDate       = expiration

                    TriggerClientEvent('muhaddil_insurances:showInsuranceCard', playerId, cardData)

                    -- Give physical insurance card item
                    giveInsuranceItem(playerId, type, expiration)

                    if not Config.UseOXLogger then
                        discordWebHookSender('🛒 Insurance Purchased', {
                            { name = '👤 Player',    value = playerName,                          inline = true },
                            { name = '🪪 ID',        value = tostring(playerId),                  inline = true },
                            { name = '📋 Plan',      value = (Config.InsuranceTypes[type] and Config.InsuranceTypes[type].label) or type, inline = true },
                            { name = '⏳ Duration',  value = duration .. ' days',                 inline = true },
                            { name = '💰 Price',     value = '$' .. tostring(price),              inline = true },
                            { name = '📅 Expires',   value = os.date('%d/%m/%Y', expiration),     inline = true },
                        }, 3066993, 'purchase')
                    else
                        lib.logger(identifier, 'muhaddil_insurances:insurance:buy', successMessage)
                    end
                else
                    TriggerClientEvent('muhaddil_insurances:Notify', playerId, 'Insurance',
                        'There was an error while contracting the insurance', 5000, 'error')
                end
            end)
    else
        TriggerClientEvent('muhaddil_insurances:Notify', playerId, 'Insurance',
            'You do not have enough money to purchase this insurance', 5000, 'error')
    end
end)

local function getInsurance(playerId, cb)
    local Player
    local identifier

    if FrameWork == "esx" then
        Player = ESX.GetPlayerFromId(playerId)
        if Player then
            identifier = Player.getIdentifier()
        end
    elseif FrameWork == "qb" then
        Player = QBCore.Functions.GetPlayer(playerId)
        if Player then
            identifier = Player.PlayerData.citizenid
        end
    end

    if Player then
        local currentTime = os.time()

        MySQL.Async.fetchAll('SELECT type, expiration FROM user_insurances WHERE identifier = @identifier', {
            ['@identifier'] = identifier
        }, function(result)
            if result[1] then
                local expiration = result[1].expiration
                if expiration <= currentTime then
                    MySQL.Async.execute('DELETE FROM user_insurances WHERE identifier = @identifier', {
                        ['@identifier'] = identifier
                    })
                    removeInsuranceItemByIdentifier(identifier)
                    cb(nil)
                else
                    local timeLeft = expiration - currentTime
                    local insuranceData = {
                        type = result[1].type,
                        timeRemaining = timeLeft,
                        expiration = expiration
                    }
                    cb(insuranceData)
                end
            else
                cb(nil)
            end
        end)
    else
        print('Error: Player is nil for playerId ' .. tostring(playerId))
        cb(nil)
    end
end

if FrameWork == "esx" then
    ESX.RegisterServerCallback('muhaddil_insurances:insurance:getInsurance', function(source, cb, playerId)
        getInsurance(playerId, cb)
    end)
elseif FrameWork == "qb" then
    QBCore.Functions.CreateCallback('muhaddil_insurances:insurance:getInsurance', function(source, cb, playerId)
        getInsurance(playerId, cb)
    end)
end

local function onPlayerLoaded(playerId)
    local Player
    local identifier

    if FrameWork == "esx" then
        Player = ESX.GetPlayerFromId(playerId)
        if Player then
            identifier = Player.getIdentifier()
        end
    elseif FrameWork == "qb" then
        Player = QBCore.Functions.GetPlayer(playerId)
        if Player then
            identifier = Player.PlayerData.citizenid
        end
    end

    if Player and identifier then
        local currentTime = os.time()
        MySQL.Async.execute(
            'DELETE FROM user_insurances WHERE identifier = @identifier AND expiration <= @graceCutoff',
            {
                ['@identifier'] = identifier,
                ['@graceCutoff'] = currentTime - (Config.ExpirationGracePeriod or 0)
            }, function(rows)
                if rows and rows > 0 then
                    removeInsuranceItem(playerId)
                end
            end)
    end
end

if FrameWork == "esx" then
    AddEventHandler('esx:playerLoaded', function(playerId, xPlayer)
        onPlayerLoaded(playerId)
    end)
elseif FrameWork == "qb" then
    AddEventHandler('QBCore:Server:PlayerLoaded', function(Player)
        onPlayerLoaded(Player.PlayerData.source)
    end)
end

function formatTime(seconds)
    if seconds < 0 then seconds = 0 end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    return string.format("%d days %02d:%02d:%02d", days, hours, minutes, secs)
end

function cleanExpiredInsurances()
    local currentTime = os.time()

    -- Fetch expired identifiers first so we can remove items from online players
    MySQL.Async.fetchAll('SELECT identifier FROM user_insurances WHERE expiration <= @currentTime', {
        ['@currentTime'] = currentTime
    }, function(rows)
        if rows and #rows > 0 then
            for _, row in ipairs(rows) do
                removeInsuranceItemByIdentifier(row.identifier)
            end
        end
    end)

    MySQL.Async.execute('DELETE FROM user_insurances WHERE expiration <= @currentTime', {
        ['@currentTime'] = currentTime
    }, function(affectedRows)
        if affectedRows > 0 then
            print('Expired insurance cleanup: ' .. affectedRows .. ' records removed.')
        end
    end)
end

local function getCronExpression(intervalInMinutes)
    if intervalInMinutes < 1 then
        error('The interval must be a positive value.')
    elseif intervalInMinutes <= 59 then
        return string.format("*/%d * * * *", intervalInMinutes)
    elseif intervalInMinutes % 60 == 0 then
        local intervalInHours = intervalInMinutes / 60
        return string.format("0 */%d * * *", intervalInHours)
    else
        error('Intervals greater than one hour must be multiples of 60.')
    end
end

local cronExpression = getCronExpression(Config.PeriodicallyDeleteInsurance)
lib.cron.new(cronExpression, function()
    print('Running scheduled expired insurance cleanup.')
    cleanExpiredInsurances()
end)

RegisterNetEvent('muhaddil_insurances:insurance:offer', function(targetPlayerId, insuranceData)
    TriggerClientEvent('muhaddil_insurances:insurance:receiveOffer', targetPlayerId, insuranceData)
end)

if Config.AutoRunSQL then
    if not pcall(function()
            local fileName = "InstallSQL.sql"
            local file = assert(io.open(GetResourcePath(GetCurrentResourceName()) .. "/" .. fileName, "rb"))
            local sql = file:read("*all")
            file:close()
            MySQL.query.await(sql)
        end) then
        print(
            "^1[SQL ERROR] There was an error while automatically running the required SQL. Don't worry, you just need to run the SQL file manually. If you've already run the SQL code previously, you can set Config.AutoRunSQL = false^0")
    end

    -- Safely add purchased_at column for existing installs (ignored if already exists)
    pcall(function()
        MySQL.query.await("ALTER TABLE `user_insurances` ADD COLUMN `purchased_at` int(11) DEFAULT NULL")
    end)
end

exports("hasValidInsurance", function(playerId)
    local Player
    local identifier

    if not playerId then
        playerId = source
    end

    if FrameWork == "esx" then
        Player = ESX.GetPlayerFromId(playerId)
        if Player then
            identifier = Player.getIdentifier()
        end
    elseif FrameWork == "qb" then
        Player = QBCore.Functions.GetPlayer(playerId)
        if Player then
            identifier = Player.PlayerData.citizenid
        end
    end

    if identifier then
        local promise = promise.new()
        MySQL.Async.fetchScalar('SELECT COUNT(*) FROM user_insurances WHERE identifier = @identifier', {
            ['@identifier'] = identifier
        }, function(result)
            if result > 0 then
                promise:resolve(true)
            else
                promise:resolve(false)
            end
        end)
        return Citizen.Await(promise)
    else
        return false
    end
end)

RegisterNetEvent('muhaddil_insurance:syncInsuranceStatus', function(playerId)
    local hasInsurance = exports['muhaddil_insurance']:hasValidInsurance(playerId)
    TriggerClientEvent('muhaddil_insurance:updateInsuranceStatus', playerId, hasInsurance)
end)

RegisterNetEvent('muhaddil_insurance:checkInsuranceExport', function(playerId)
    local requestingPlayer = source
    local targetPlayerId = playerId or requestingPlayer
    local hasInsurance = exports['muhaddil_insurance']:hasValidInsurance(targetPlayerId)

    TriggerClientEvent('muhaddil_insurance:insuranceResult', requestingPlayer, hasInsurance)
end)

lib.callback.register('getPlayerNameInGame', function(source, targetId)
    local playerData = { firstname = "Unknown", lastname = "" }
    
    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(targetId)
        if not xPlayer then return playerData end

        local result = MySQL.Sync.fetchAll('SELECT firstname, lastname FROM `users` WHERE identifier = @identifier', {
            ['@identifier'] = xPlayer.identifier
        })

        if result[1] then
            playerData.firstname = result[1].firstname or "Unknown"
            playerData.lastname = result[1].lastname or ""
        end
    elseif FrameWork == "qb" then
        local player = QBCore.Functions.GetPlayer(targetId)
        if not player then return playerData end

        playerData.firstname = player.PlayerData.charinfo.firstname
        playerData.lastname = player.PlayerData.charinfo.lastname
    end

    return playerData
end)

lib.callback.register('muhaddil_insurances:getLocaleData', function(source)
    local resourceName = GetCurrentResourceName()
    local locale = json.decode(LoadResourceFile(resourceName, ('locales/%s.json'):format(Config.NUILocale)))
    return locale
end)

-- Fetch full player card data (name, dob, gender) for the insurance card display
lib.callback.register('muhaddil_insurances:getCardData', function(source)
    local cardData = {
        name   = "Unknown",
        dob    = "—",
        gender = "—",
    }

    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return cardData end

        local result = MySQL.Sync.fetchAll(
            'SELECT firstname, lastname, dateofbirth, sex FROM `users` WHERE identifier = @identifier',
            { ['@identifier'] = xPlayer.identifier }
        )

        if result and result[1] then
            local row = result[1]
            cardData.name   = (row.firstname or '') .. ' ' .. (row.lastname or '')
            cardData.dob    = row.dateofbirth or '—'
            cardData.gender = (row.sex == 'm' or row.sex == 'male') and 'Male' or
                              (row.sex == 'f' or row.sex == 'female') and 'Female' or
                              (row.sex or '—')
        end

    elseif FrameWork == "qb" then
        local player = QBCore.Functions.GetPlayer(source)
        if not player then return cardData end

        local ci = player.PlayerData.charinfo
        cardData.name   = (ci.firstname or '') .. ' ' .. (ci.lastname or '')
        cardData.dob    = ci.birthdate or '—'
        cardData.gender = (ci.gender == 0) and 'Male' or
                          (ci.gender == 1) and 'Female' or '—'
    end

    return cardData
end)

-- Fetch all active insurances (ambulance use — returns name, type, days left)
lib.callback.register('muhaddil_insurances:getAllInsurances', function(source)
    -- Job check
    local srcJob
    if FrameWork == "esx" then
        local xSrc = ESX.GetPlayerFromId(source)
        if xSrc then srcJob = xSrc.job.name end
    elseif FrameWork == "qb" then
        local qSrc = QBCore.Functions.GetPlayer(source)
        if qSrc then srcJob = qSrc.PlayerData.job.name end
    end
    local allowed = false
    for _, job in ipairs(Config.AllowedJobs) do
        if srcJob == job then allowed = true; break end
    end
    if not allowed then return nil end

    local currentTime = os.time()
    local rows = MySQL.Sync.fetchAll(
        'SELECT identifier, type, expiration FROM user_insurances WHERE expiration > @now ORDER BY expiration ASC',
        { ['@now'] = currentTime }
    )
    if not rows or #rows == 0 then return {} end

    local list = {}
    for _, row in ipairs(rows) do
        local timeLeft  = row.expiration - currentTime
        local days      = math.floor(timeLeft / 86400)
        local hours     = math.floor((timeLeft % 86400) / 3600)
        local name      = row.identifier
        local expiredIn = days .. 'd ' .. hours .. 'h'

        -- Try to resolve name from framework
        if FrameWork == "esx" then
            local result = MySQL.Sync.fetchAll(
                'SELECT firstname, lastname FROM `users` WHERE identifier = @id',
                { ['@id'] = row.identifier }
            )
            if result and result[1] then
                name = (result[1].firstname or '') .. ' ' .. (result[1].lastname or '')
            end
        elseif FrameWork == "qb" then
            -- QB: scan online players for matching citizenid
            local players = QBCore.Functions.GetPlayers()
            for _, pid in ipairs(players) do
                local p = QBCore.Functions.GetPlayer(pid)
                if p and p.PlayerData.citizenid == row.identifier then
                    local ci = p.PlayerData.charinfo
                    name = (ci.firstname or '') .. ' ' .. (ci.lastname or '')
                    break
                end
            end
        end

        table.insert(list, {
            name       = name,
            identifier = row.identifier,
            type       = row.type,
            expiredIn  = expiredIn,
            days       = days,
            hours      = hours,
        })
    end
    return list
end)

-- ============================================================
-- Admin Job Check (defined here so all commands below can use it)
-- ============================================================
local function isAdminJob(source)
    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(source)
        if not xPlayer then return false end
        for _, job in ipairs(Config.AdminJobs) do
            if xPlayer.job.name == job then return true end
        end
    elseif FrameWork == "qb" then
        local player = QBCore.Functions.GetPlayer(source)
        if not player then return false end
        for _, job in ipairs(Config.AdminJobs) do
            if player.PlayerData.job.name == job then return true end
        end
    end
    return false
end

RegisterCommand("checkinsuranceid", function(source, args)
    local src = source
    if not isAdminJob(src) then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'No permission.', type = 'error' })
        return
    end

    local targetId = tonumber(args[1])

    if not targetId then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Error',
            description = 'Invalid ID provided',
            type = 'error'
        })
        return
    end

    local hasInsurance = exports['muhaddil_insurance']:hasValidInsurance(targetId)

    if hasInsurance then
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Insurance Check',
            description = 'Player HAS valid insurance',
            type = 'success'
        })
    else
        TriggerClientEvent('ox_lib:notify', src, {
            title = 'Insurance Check',
            description = 'Player DOES NOT have valid insurance',
            type = 'error'
        })
    end
end)

-- ============================================================
-- Show Card to Another Player (relay)
-- ============================================================
RegisterServerEvent('muhaddil_insurances:showCardToPlayer')
AddEventHandler('muhaddil_insurances:showCardToPlayer', function(targetServerId, senderServerId)
    local src = source
    local showerId = senderServerId or src

    -- Verify the shower has active insurance
    local identifier
    if FrameWork == "esx" then
        local xPlayer = ESX.GetPlayerFromId(showerId)
        if not xPlayer then return end
        identifier = xPlayer.identifier
    elseif FrameWork == "qb" then
        local qPlayer = QBCore.Functions.GetPlayer(showerId)
        if not qPlayer then return end
        identifier = qPlayer.PlayerData.citizenid
    end

    MySQL.Async.fetchAll('SELECT type, expiration FROM user_insurances WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(result)
        if not result or not result[1] then
            TriggerClientEvent('muhaddil_insurances:Notify', showerId, 'Insurance',
                'You have no active insurance to show.', 5000, 'error')
            return
        end

        local expiration = result[1].expiration
        if expiration <= os.time() then
            TriggerClientEvent('muhaddil_insurances:Notify', showerId, 'Insurance',
                'Your insurance has expired.', 5000, 'error')
            return
        end

        -- Build card data
        local cardData = { insuranceType = (Config.InsuranceTypes[result[1].type] and Config.InsuranceTypes[result[1].type].label) or result[1].type, startDate = os.time(), endDate = expiration }

        if FrameWork == "esx" then
            local xPlayer = ESX.GetPlayerFromId(showerId)
            local row = MySQL.Sync.fetchAll(
                'SELECT firstname, lastname, dateofbirth, sex FROM `users` WHERE identifier = @identifier',
                { ['@identifier'] = identifier }
            )
            if row and row[1] then
                cardData.name   = (row[1].firstname or '') .. ' ' .. (row[1].lastname or '')
                cardData.dob    = row[1].dateofbirth or '—'
                cardData.gender = (row[1].sex == 'm' or row[1].sex == 'male') and 'Male' or
                                  (row[1].sex == 'f' or row[1].sex == 'female') and 'Female' or (row[1].sex or '—')
            end
        elseif FrameWork == "qb" then
            local qPlayer = QBCore.Functions.GetPlayer(showerId)
            if qPlayer then
                local ci = qPlayer.PlayerData.charinfo
                cardData.name   = (ci.firstname or '') .. ' ' .. (ci.lastname or '')
                cardData.dob    = ci.birthdate or '—'
                cardData.gender = (ci.gender == 0) and 'Male' or (ci.gender == 1) and 'Female' or '—'
            end
        end

        -- Send card to the target player
        TriggerClientEvent('muhaddil_insurances:receiveShownCard', targetServerId, cardData)
    end)
end)

-- ============================================================
-- Renewal Event
-- ============================================================
RegisterServerEvent('muhaddil_insurances:insurance:renew')
AddEventHandler('muhaddil_insurances:insurance:renew', function(data, accountType)
    if not Config.AllowRenewal then return end

    local source = source
    local xPlayer, identifier, playerName

    if FrameWork == "esx" then
        xPlayer = ESX.GetPlayerFromId(source)
        identifier = xPlayer.identifier
        playerName = xPlayer.getName() or identifier
    elseif FrameWork == "qb" then
        xPlayer = QBCore.Functions.GetPlayer(source)
        identifier = xPlayer.PlayerData.citizenid
        playerName = xPlayer.PlayerData.charinfo.firstname .. " " .. xPlayer.PlayerData.charinfo.lastname
    end

    local insuranceType = Config.InsuranceTypes[data.type]
    if not insuranceType then
        TriggerClientEvent('muhaddil_insurances:Notify', source, 'Insurance', 'Invalid insurance type.', 5000, 'error')
        return
    end

    MySQL.Async.fetchAll('SELECT expiration FROM user_insurances WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(result)
        local currentTime = os.time()
        local currentExpiration = result[1] and result[1].expiration or currentTime
        local daysLeft = math.floor((currentExpiration - currentTime) / 86400)

        if daysLeft > Config.RenewalMinDaysLeft then
            TriggerClientEvent('muhaddil_insurances:Notify', source, 'Insurance',
                'You can only renew when you have ' .. Config.RenewalMinDaysLeft .. ' days or less remaining.', 5000, 'error')
            return
        end

        local price = insuranceType.price
        local duration = insuranceType.duration
        local success = tryPay(xPlayer, accountType, price)

        if success then
            local baseTime = math.max(currentExpiration, currentTime)
            local newExpiration = baseTime + (duration * 24 * 60 * 60)

            MySQL.Async.execute(
                'INSERT INTO user_insurances (identifier, type, expiration, purchased_at) VALUES (@identifier, @type, @expiration, @purchased_at) ON DUPLICATE KEY UPDATE type = @type, expiration = @expiration, purchased_at = @purchased_at',
                {
                    ['@identifier'] = identifier,
                    ['@type'] = data.type,
                    ['@expiration'] = newExpiration,
                    ['@purchased_at'] = currentTime
                }, function(rowsChanged)
                    if rowsChanged > 0 then
                        TriggerClientEvent('muhaddil_insurances:Notify', source, 'Insurance',
                            'Insurance renewed: ' .. data.type .. ' for ' .. duration .. ' more days.', 5000, 'success')
                        local msg = "Player **" .. playerName .. "** renewed **" .. data.type .. "** insurance for **" .. duration .. "** days. Price: $" .. price
                        if not Config.UseOXLogger then
                            discordWebHookSender('🔄 Insurance Renewed', {
                                { name = '👤 Player',   value = playerName,                                                                    inline = true },
                                { name = '📋 Plan',     value = (Config.InsuranceTypes[data.type] and Config.InsuranceTypes[data.type].label) or data.type, inline = true },
                                { name = '⏳ Duration', value = duration .. ' days',                                                           inline = true },
                                { name = '💰 Price',    value = '$' .. tostring(price),                                                        inline = true },
                                { name = '📅 Expires',  value = os.date('%d/%m/%Y', newExpiration),                                            inline = true },
                            }, 3066993, 'purchase')
                        else
                            lib.logger(identifier, 'muhaddil_insurances:insurance:renew', msg)
                        end
                    end
                end)
        else
            TriggerClientEvent('muhaddil_insurances:Notify', source, 'Insurance',
                'You do not have enough money to renew this insurance.', 5000, 'error')
        end
    end)
end)

-- ============================================================
-- Admin Commands: grantinsurance / revokeinsurance
-- ============================================================

-- /grantinsurance [targetId] [type] [days]
RegisterCommand("grantinsurance", function(source, args)
    local src = source
    if not isAdminJob(src) then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'No permission.', type = 'error' })
        return
    end

    local targetId = tonumber(args[1])
    local insType = args[2]
    local days = tonumber(args[3]) or 30

    if not targetId or not insType then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Usage: /grantinsurance [id] [type] [days]', type = 'error' })
        return
    end

    local xPlayer, identifier, playerName
    if FrameWork == "esx" then
        xPlayer = ESX.GetPlayerFromId(targetId)
        if not xPlayer then
            TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Player not found.', type = 'error' })
            return
        end
        identifier = xPlayer.identifier
        playerName = xPlayer.getName() or identifier
    elseif FrameWork == "qb" then
        xPlayer = QBCore.Functions.GetPlayer(targetId)
        if not xPlayer then
            TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Player not found.', type = 'error' })
            return
        end
        identifier = xPlayer.PlayerData.citizenid
        playerName = xPlayer.PlayerData.charinfo.firstname .. " " .. xPlayer.PlayerData.charinfo.lastname
    end

    local expiration = os.time() + (days * 24 * 60 * 60)
    MySQL.Async.execute(
        'INSERT INTO user_insurances (identifier, type, expiration, purchased_at) VALUES (@identifier, @type, @expiration, @purchased_at) ON DUPLICATE KEY UPDATE type = @type, expiration = @expiration, purchased_at = @purchased_at',
        { ['@identifier'] = identifier, ['@type'] = insType, ['@expiration'] = expiration, ['@purchased_at'] = os.time() },
        function(rowsChanged)
            if rowsChanged > 0 then
                TriggerClientEvent('ox_lib:notify', src, { title = 'Insurance', description = 'Granted ' .. insType .. ' insurance to ' .. playerName .. ' for ' .. days .. ' days.', type = 'success' })
                TriggerClientEvent('muhaddil_insurances:Notify', targetId, 'Insurance', 'You have been granted ' .. insType .. ' insurance for ' .. days .. ' days.', 5000, 'success')
                giveInsuranceItem(targetId, insType, expiration)
                local msg = "Admin granted **" .. insType .. "** insurance to **" .. playerName .. "** (ID: " .. targetId .. ") for **" .. days .. "** days."
                if not Config.UseOXLogger then
                    discordWebHookSender('🎁 Insurance Granted', {
                        { name = '👤 Player',    value = playerName,                                                                    inline = true },
                        { name = '🪪 ID',        value = tostring(targetId),                                                           inline = true },
                        { name = '📋 Plan',      value = (Config.InsuranceTypes[insType] and Config.InsuranceTypes[insType].label) or insType, inline = true },
                        { name = '⏳ Duration',  value = days .. ' days',                                                              inline = true },
                        { name = '📅 Expires',   value = os.date('%d/%m/%Y', expiration),                                             inline = true },
                        { name = '👮 Granted By', value = 'Admin (ID: ' .. tostring(src) .. ')',                                      inline = true },
                    }, 3447003, 'grant')
                else
                    lib.logger(identifier, 'muhaddil_insurances:grantinsurance', msg)
                end
            end
        end)
end)

-- /revokeinsurance [targetId]
RegisterCommand("revokeinsurance", function(source, args)
    local src = source
    if not isAdminJob(src) then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'No permission.', type = 'error' })
        return
    end

    local targetId = tonumber(args[1])
    if not targetId then
        TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Usage: /revokeinsurance [id]', type = 'error' })
        return
    end

    local xPlayer, identifier, playerName
    if FrameWork == "esx" then
        xPlayer = ESX.GetPlayerFromId(targetId)
        if not xPlayer then
            TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Player not found.', type = 'error' })
            return
        end
        identifier = xPlayer.identifier
        playerName = xPlayer.getName() or identifier
    elseif FrameWork == "qb" then
        xPlayer = QBCore.Functions.GetPlayer(targetId)
        if not xPlayer then
            TriggerClientEvent('ox_lib:notify', src, { title = 'Error', description = 'Player not found.', type = 'error' })
            return
        end
        identifier = xPlayer.PlayerData.citizenid
        playerName = xPlayer.PlayerData.charinfo.firstname .. " " .. xPlayer.PlayerData.charinfo.lastname
    end

    MySQL.Async.execute('DELETE FROM user_insurances WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(rowsChanged)
        if rowsChanged > 0 then
            removeInsuranceItem(targetId)
            TriggerClientEvent('ox_lib:notify', src, { title = 'Insurance', description = 'Revoked insurance from ' .. playerName .. '.', type = 'success' })
            TriggerClientEvent('muhaddil_insurances:Notify', targetId, 'Insurance', 'Your insurance has been revoked by an admin.', 5000, 'error')
            local msg = "Admin revoked insurance from **" .. playerName .. "** (ID: " .. targetId .. ")."
            if not Config.UseOXLogger then
                discordWebHookSender('❌ Insurance Revoked (Admin)', {
                    { name = '👤 Player',     value = playerName,             inline = true },
                    { name = '🪪 ID',         value = tostring(targetId),     inline = true },
                    { name = '👮 Revoked By', value = 'Admin (ID: ' .. tostring(src) .. ')', inline = true },
                }, 15158332, 'revoke')
            else
                lib.logger(identifier, 'muhaddil_insurances:revokeinsurance', msg)
            end
        else
            TriggerClientEvent('ox_lib:notify', src, { title = 'Insurance', description = playerName .. ' has no active insurance.', type = 'error' })
        end
    end)
end)

-- Revoke ALL active insurances at once
RegisterServerEvent('muhaddil_insurances:insurance:revokeAll')
AddEventHandler('muhaddil_insurances:insurance:revokeAll', function()
    local src = source

    -- Job + grade check
    local srcJob, srcGrade = nil, 0
    if FrameWork == "esx" then
        local xSrc = ESX.GetPlayerFromId(src)
        if xSrc then srcJob = xSrc.job.name; srcGrade = xSrc.job.grade end
    elseif FrameWork == "qb" then
        local qSrc = QBCore.Functions.GetPlayer(src)
        if qSrc then srcJob = qSrc.PlayerData.job.name; srcGrade = qSrc.PlayerData.job.grade.level end
    end
    local allowed = false
    for _, job in ipairs(Config.AllowedJobs) do
        if srcJob == job then allowed = true; break end
    end
    if not allowed or srcGrade < (Config.RevokeMinGrade or 0) then
        TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'You do not have permission.', 5000, 'error')
        return
    end

    -- Fetch all identifiers before deleting so we can notify online players
    local rows = MySQL.Sync.fetchAll('SELECT identifier FROM user_insurances', {})

    MySQL.Async.execute('DELETE FROM user_insurances', {}, function(rowsChanged)
        if rowsChanged and rowsChanged > 0 then
            -- Notify + remove item from any online players
            if rows then
                for _, row in ipairs(rows) do
                    removeInsuranceItemByIdentifier(row.identifier)
                    if FrameWork == "esx" then
                        local players = ESX.GetPlayers()
                        for _, pid in ipairs(players) do
                            local xp = ESX.GetPlayerFromId(pid)
                            if xp and xp.identifier == row.identifier then
                                TriggerClientEvent('muhaddil_insurances:Notify', pid, 'Insurance', 'Your insurance has been revoked.', 5000, 'error')
                                break
                            end
                        end
                    elseif FrameWork == "qb" then
                        local players = QBCore.Functions.GetPlayers()
                        for _, pid in ipairs(players) do
                            local p = QBCore.Functions.GetPlayer(pid)
                            if p and p.PlayerData.citizenid == row.identifier then
                                TriggerClientEvent('muhaddil_insurances:Notify', pid, 'Insurance', 'Your insurance has been revoked.', 5000, 'error')
                                break
                            end
                        end
                    end
                end
            end
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'All insurances have been revoked (' .. rowsChanged .. ' total).', 5000, 'success')
            local msg = "**All insurances revoked** (" .. rowsChanged .. " records) by job: " .. (srcJob or 'unknown') .. "."
            if not Config.UseOXLogger then
                discordWebHookSender('🗑️ All Insurances Revoked', {
                    { name = '📊 Total Revoked', value = tostring(rowsChanged),                inline = true },
                    { name = '👮 Revoked By',    value = (srcJob or 'Unknown') .. ' (Grade: ' .. (srcGrade or 0) .. ')', inline = true },
                    { name = '⚠️ Action',        value = 'All active insurances deleted',      inline = false },
                }, 15158332, 'revoke')
            else
                lib.logger('system', 'muhaddil_insurances:insurance:revokeAll', msg)
            end
        else
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'No active insurances to revoke.', 5000, 'error')
        end
    end)
end)

-- Revoke insurance by identifier (works for offline players)
RegisterServerEvent('muhaddil_insurances:insurance:revokeByIdentifier')
AddEventHandler('muhaddil_insurances:insurance:revokeByIdentifier', function(identifier, playerName)
    local src = source

    -- Job + grade check
    local srcJob, srcGrade = nil, 0
    if FrameWork == "esx" then
        local xSrc = ESX.GetPlayerFromId(src)
        if xSrc then srcJob = xSrc.job.name; srcGrade = xSrc.job.grade end
    elseif FrameWork == "qb" then
        local qSrc = QBCore.Functions.GetPlayer(src)
        if qSrc then srcJob = qSrc.PlayerData.job.name; srcGrade = qSrc.PlayerData.job.grade.level end
    end
    local allowed = false
    for _, job in ipairs(Config.AllowedJobs) do
        if srcJob == job then allowed = true; break end
    end
    if not allowed or srcGrade < (Config.RevokeMinGrade or 0) then
        TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'You do not have permission to revoke insurance.', 5000, 'error')
        return
    end

    MySQL.Async.execute('DELETE FROM user_insurances WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(rowsChanged)
        if rowsChanged > 0 then
            -- Remove item if player is online
            removeInsuranceItemByIdentifier(identifier)
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'Revoked insurance from ' .. (playerName or identifier) .. '.', 5000, 'success')
            -- Notify the target if online
            if FrameWork == "esx" then
                local players = ESX.GetPlayers()
                for _, pid in ipairs(players) do
                    local xp = ESX.GetPlayerFromId(pid)
                    if xp and xp.identifier == identifier then
                        TriggerClientEvent('muhaddil_insurances:Notify', pid, 'Insurance', 'Your insurance has been revoked.', 5000, 'error')
                        break
                    end
                end
            elseif FrameWork == "qb" then
                local players = QBCore.Functions.GetPlayers()
                for _, pid in ipairs(players) do
                    local p = QBCore.Functions.GetPlayer(pid)
                    if p and p.PlayerData.citizenid == identifier then
                        TriggerClientEvent('muhaddil_insurances:Notify', pid, 'Insurance', 'Your insurance has been revoked.', 5000, 'error')
                        break
                    end
                end
            end
            local msg = "Insurance revoked from **" .. (playerName or identifier) .. "** (identifier: " .. identifier .. ") by job: " .. (srcJob or 'unknown') .. "."
            if not Config.UseOXLogger then
                discordWebHookSender('❌ Insurance Revoked', {
                    { name = '👤 Player',     value = playerName or identifier,                                inline = true },
                    { name = '🆔 Identifier', value = identifier,                                              inline = true },
                    { name = '👮 Revoked By', value = (srcJob or 'Unknown') .. ' (Grade: ' .. (srcGrade or 0) .. ')', inline = true },
                }, 15158332, 'revoke')
            else
                lib.logger(identifier, 'muhaddil_insurances:insurance:revokeByIdentifier', msg)
            end
        else
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', (playerName or identifier) .. ' has no active insurance.', 5000, 'error')
        end
    end)
end)
RegisterServerEvent('muhaddil_insurances:insurance:revoke')
AddEventHandler('muhaddil_insurances:insurance:revoke', function(targetId)
    local src = source

    -- Job + grade check
    local srcJob, srcGrade = nil, 0
    if FrameWork == "esx" then
        local xSrc = ESX.GetPlayerFromId(src)
        if xSrc then srcJob = xSrc.job.name; srcGrade = xSrc.job.grade end
    elseif FrameWork == "qb" then
        local qSrc = QBCore.Functions.GetPlayer(src)
        if qSrc then srcJob = qSrc.PlayerData.job.name; srcGrade = qSrc.PlayerData.job.grade.level end
    end

    local allowed = false
    for _, job in ipairs(Config.AllowedJobs) do
        if srcJob == job then allowed = true; break end
    end
    if not allowed or srcGrade < (Config.RevokeMinGrade or 0) then
        TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'You do not have permission to revoke insurance.', 5000, 'error')
        return
    end

    local xPlayer, identifier, playerName
    if FrameWork == "esx" then
        xPlayer = ESX.GetPlayerFromId(targetId)
        if not xPlayer then
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'Player not found.', 5000, 'error')
            return
        end
        identifier = xPlayer.identifier
        playerName = xPlayer.getName() or identifier
    elseif FrameWork == "qb" then
        xPlayer = QBCore.Functions.GetPlayer(targetId)
        if not xPlayer then
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'Player not found.', 5000, 'error')
            return
        end
        identifier = xPlayer.PlayerData.citizenid
        playerName = xPlayer.PlayerData.charinfo.firstname .. ' ' .. xPlayer.PlayerData.charinfo.lastname
    end

    MySQL.Async.execute('DELETE FROM user_insurances WHERE identifier = @identifier', {
        ['@identifier'] = identifier
    }, function(rowsChanged)
        if rowsChanged > 0 then
            removeInsuranceItem(targetId)
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', 'Revoked insurance from ' .. playerName .. '.', 5000, 'success')
            TriggerClientEvent('muhaddil_insurances:Notify', targetId, 'Insurance', 'Your insurance has been revoked.', 5000, 'error')
            local msg = "**" .. playerName .. "** (ID: " .. targetId .. ") had their insurance revoked by job: " .. (srcJob or 'unknown') .. " (grade: " .. srcGrade .. ")."
            if not Config.UseOXLogger then
                discordWebHookSender('❌ Insurance Revoked', {
                    { name = '👤 Player',     value = playerName,                                                    inline = true },
                    { name = '🪪 ID',         value = tostring(targetId),                                            inline = true },
                    { name = '👮 Revoked By', value = (srcJob or 'Unknown') .. ' (Grade: ' .. srcGrade .. ')',       inline = true },
                }, 15158332, 'revoke')
            else
                lib.logger(identifier, 'muhaddil_insurances:insurance:revoke', msg)
            end
        else
            TriggerClientEvent('muhaddil_insurances:Notify', src, 'Insurance', playerName .. ' has no active insurance.', 5000, 'error')
        end
    end)
end)

-- ============================================================
-- Insurance Card Item — useable registration
-- ============================================================
if Config.GivePhysicalCard then
    if FrameWork == "esx" then
        ESX.RegisterUsableItem(Config.InsuranceCardItem, function(source)
            TriggerClientEvent('muhaddil_insurances:useInsuranceCard', source)
        end)
    elseif FrameWork == "qb" then
        QBCore.Functions.CreateUseableItem(Config.InsuranceCardItem, function(source)
            TriggerClientEvent('muhaddil_insurances:useInsuranceCard', source)
        end)
    end

    -- ox_inventory useable registration (works alongside ESX/QB)
    if GetResourceState('ox_inventory') == 'started' then
        exports.ox_inventory:registerHook('swapSlot', function(payload)
            return true
        end)
        AddEventHandler('ox_inventory:usedItem', function(source, item)
            if item.name == Config.InsuranceCardItem then
                TriggerClientEvent('muhaddil_insurances:useInsuranceCard', source)
            end
        end)
    end
end
