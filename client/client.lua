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

lib.locale()

-- Notification Wrapper
function Notify(msgtitle, msg, time, type2)
    if Config.UseOXNotifications then
        lib.notify({
            title = msgtitle,
            description = msg,
            showDuration = true,
            type = type2,
            style = {
                backgroundColor = 'rgba(0, 0, 0, 0.75)',
                color = 'rgba(255, 255, 255, 1)',
                ['.description'] = {
                    color = '#909296',
                    backgroundColor = 'transparent'
                }
            }
        })
    else
        if FrameWork == 'qb' then
            QBCore.Functions.Notify(msg, type2, time)
        elseif FrameWork == 'esx' then
            TriggerEvent('esx:showNotification', msg, type2, time)
        end
    end
end

RegisterNetEvent("muhaddil_insurances:Notify")
AddEventHandler("muhaddil_insurances:Notify", function(msgtitle, msg, time, type)
    Notify(msgtitle, msg, time, type)
end)

-- Job Access Check
function CanAccessInsurance()
    local playerJob = nil

    if FrameWork == "esx" then
        playerJob = ESX.GetPlayerData().job.name
    elseif FrameWork == "qb" then
        playerJob = QBCore.Functions.GetPlayerData().job.name
    end

    if not Config.OnlyAllowedJobs then
        return true
    end

    if #Config.AllowedJobs == 0 then
        return true
    end

    for _, job in pairs(Config.AllowedJobs) do
        if playerJob == job then
            return true
        end
    end

    return false
end

-- Target/Zone Creation
function TargetingBoxZone(name, coords, x, y, z, list1, list2, list3)
    if not coords or (not coords.x and not coords.z) then
        print("Error: coordinates not defined or incorrect.")
        return
    end

    local adjustedCoords = coords

    if coords.w then
        adjustedCoords = vector3(coords.x, coords.y, coords.z - 1)
    else
        adjustedCoords = vector3(coords.x, coords.y, coords.z - 1)
    end

    if Config.UseOxTarget then
        exports.ox_target:addBoxZone({
            coords = vec3(coords),
            size = vec3(x, y, z),
            rotation = 0,
            debug = false,
            drawSprite = true,
            options = {
                list1,
                list2,
                list3,
            }
        })
    else
        exports[Config.TargetName]:AddBoxZone(name, adjustedCoords, x, y, {
            name = name,
            heading = 0,
            debugPoly = false,
            minZ = adjustedCoords.z - (z / 2),
            maxZ = adjustedCoords.z + (z / 2),
        }, {
            options = {
                list1,
                list2,
                list3,
            },
            distance = Config.TargetDistance
        })
    end
end

-- Initialization of Zones (legacy box zones from Config.Locations)
CreateThread(function()
    for k, v in pairs(Config.Locations["insurances"]) do
        TargetingBoxZone("insurances" .. k, v, 3.5, 2, 2,
            {
                type = "client",
                icon = Config.TargetIcon,
                event = "muhaddil_insurances:openMenu",
                label = Config.ZoneLabel or 'Medical Insurance',
            }
        )
    end
end)

-- Forward-declare so event handlers below can reference it
local openUnifiedMenu
local openBuyMenu

RegisterNetEvent('muhaddil_insurances:openMenu')
AddEventHandler('muhaddil_insurances:openMenu', function()
    openBuyMenu()
end)

-- Events and Commands
RegisterNetEvent('muhaddil_insurances:insurance:buy')
AddEventHandler('muhaddil_insurances:insurance:buy', function(data)
    local accountType = Config.Account
    TriggerServerEvent('muhaddil_insurances:insurance:buy', data, accountType)
end)

-- ============================================================
-- Unified /insurance command (replaces /sellinsurances + /checkInsurance)
-- ============================================================
local function getPlayerJob()
    if FrameWork == "esx" then
        return ESX.GetPlayerData().job.name
    elseif FrameWork == "qb" then
        return QBCore.Functions.GetPlayerData().job.name
    end
    return nil
end

local function getPlayerJobGrade()
    if FrameWork == "esx" then
        return ESX.GetPlayerData().job.grade
    elseif FrameWork == "qb" then
        return QBCore.Functions.GetPlayerData().job.grade.level
    end
    return 0
end

local function isAmbulance()
    local job = getPlayerJob()
    for _, v in ipairs(Config.AllowedJobs) do
        if v == job then return true end
    end
    return false
end

local function canRevokeInsurance()
    if not isAmbulance() then return false end
    return getPlayerJobGrade() >= Config.RevokeMinGrade
end

openUnifiedMenu = function()
    if not isAmbulance() then
        Notify(Config.AccessDeniedTitle, Config.AccessDeniedMessage, Config.NotificationDuration, "error")
        return
    end

    -- Helper: build nearby player list
    local function getNearbyList(radius)
        local nearby = lib.getNearbyPlayers(GetEntityCoords(PlayerPedId()), radius, false)
        if not nearby or #nearby == 0 then return nil end
        local list = {}
        for _, p in ipairs(nearby) do
            local sid      = GetPlayerServerId(p.id)
            local nameData = lib.callback.await('getPlayerNameInGame', false, sid)
            local dist     = math.floor(#(GetEntityCoords(PlayerPedId()) - GetEntityCoords(GetPlayerPed(p.id))))
            table.insert(list, {
                title       = (nameData and nameData.firstname or 'Player') .. ' ' .. (nameData and nameData.lastname or ''),
                description = dist .. 'm away',
                value       = sid
            })
        end
        return list
    end

    local canRevoke = canRevokeInsurance()

    local options = {
        -- ── Insurance List ───────────────────────────────────
        {
            title       = 'Insurance List',
            description = 'View all players with active insurance',
            icon        = 'fa-solid fa-list',
            onSelect    = function()
                local list = lib.callback.await('muhaddil_insurances:getAllInsurances', false)
                if not list then
                    Notify('Insurance', 'You do not have permission.', Config.NotificationDuration, 'error')
                    return
                end
                if #list == 0 then
                    Notify('Insurance', 'No active insurances found.', Config.NotificationDuration, 'error')
                    return
                end
                local listOptions = {}

                -- ── Revoke All (top, grade-gated) ─────────────
                if canRevoke then
                    table.insert(listOptions, {
                        title       = 'Revoke All Insurances',
                        description = 'Remove ALL ' .. #list .. ' active insurance(s)',
                        icon        = 'fa-solid fa-trash',
                        iconColor   = '#f87171',
                        onSelect    = function()
                            local confirm = lib.alertDialog({
                                header   = 'Revoke All Insurances',
                                content  = 'Are you sure you want to revoke **all ' .. #list .. '** active insurances?\n\nThis cannot be undone.',
                                centered = true,
                                cancel   = true,
                            })
                            if confirm == 'confirm' then
                                TriggerServerEvent('muhaddil_insurances:insurance:revokeAll')
                            end
                        end
                    })
                end

                -- ── Individual entries ────────────────────────
                for _, entry in ipairs(list) do
                    local color = entry.days <= 1 and '#f87171' or entry.days <= 3 and '#fbbf24' or '#4ade80'
                    table.insert(listOptions, {
                        title       = entry.name,
                        description = entry.type:upper() .. '  •  Expires in: ' .. entry.expiredIn,
                        icon        = 'fa-solid fa-id-card',
                        iconColor   = color,
                        onSelect    = canRevoke and function()
                            local confirm = lib.alertDialog({
                                header   = 'Revoke Insurance',
                                content  = 'Revoke insurance for **' .. entry.name .. '**?\n\nPlan: ' .. entry.type:upper() .. '\nExpires in: ' .. entry.expiredIn,
                                centered = true,
                                cancel   = true,
                            })
                            if confirm == 'confirm' then
                                TriggerServerEvent('muhaddil_insurances:insurance:revokeByIdentifier', entry.identifier, entry.name)
                            end
                        end or nil,
                        disabled    = not canRevoke,
                    })
                end
                lib.registerContext({ id = 'insurance_list_menu', title = 'Active Insurances (' .. #list .. ')', options = listOptions })
                lib.showContext('insurance_list_menu')
            end
        },

        -- ── Check Insurance ──────────────────────────────────
        {
            title       = 'Check Insurance',
            description = 'Check insurance status of a nearby player',
            icon        = 'fa-solid fa-magnifying-glass',
            onSelect    = function()
                local playerList = getNearbyList(10.0)
                if not playerList then
                    Notify('Insurance', locale('no_nearby_players'), Config.NotificationDuration, 'error')
                    return
                end
                local sel = lib.inputDialog('Check Insurance', {
                    { type = 'select', label = 'Select Player', options = playerList, required = true }
                })
                if not sel or not sel[1] then return end
                local targetId = sel[1]
                local function onResult(data)
                    if data then
                        local d = math.floor(data.timeRemaining / 86400)
                        local h = math.floor((data.timeRemaining % 86400) / 3600)
                        Notify('Insurance Check',
                            'Player has ' .. data.type:upper() .. ' insurance — ' .. d .. ' day(s), ' .. h .. ' hr(s) left',
                            Config.NotificationDuration, 'success')
                    else
                        Notify('Insurance Check', 'Player has NO active insurance', Config.NotificationDuration, 'error')
                    end
                end
                if FrameWork == "esx" then
                    ESX.TriggerServerCallback('muhaddil_insurances:insurance:getInsurance', onResult, targetId)
                elseif FrameWork == "qb" then
                    QBCore.Functions.TriggerCallback('muhaddil_insurances:insurance:getInsurance', onResult, targetId)
                end
            end
        },
    }

    -- ── Revoke Nearby (grade-gated) ───────────────────────────
    if canRevoke then
        table.insert(options, {
            title       = 'Revoke Insurance',
            description = 'Remove insurance from a nearby player',
            icon        = 'fa-solid fa-ban',
            iconColor   = '#f87171',
            onSelect    = function()
                local playerList = getNearbyList(10.0)
                if not playerList then
                    Notify('Insurance', locale('no_nearby_players'), Config.NotificationDuration, 'error')
                    return
                end
                local sel = lib.inputDialog('Revoke Insurance', {
                    { type = 'select', label = 'Select Player', options = playerList, required = true }
                })
                if not sel or not sel[1] then return end
                local targetId = sel[1]
                local confirm = lib.alertDialog({
                    header   = 'Revoke Insurance',
                    content  = 'Are you sure you want to revoke this player\'s insurance?',
                    centered = true,
                    cancel   = true,
                })
                if confirm == 'confirm' then
                    TriggerServerEvent('muhaddil_insurances:insurance:revoke', targetId)
                end
            end
        })
    end

    lib.registerContext({ id = 'insurance_ambulance_menu', title = 'Player Insurance', options = options })
    lib.showContext('insurance_ambulance_menu')
end

-- ============================================================
-- Buy menu: opens the insurance buying NUI for ANY player
-- ============================================================
openBuyMenu = function()
    local playerId = GetPlayerServerId(PlayerId())

    local function showBuyNUI(insuranceData)
        OpenInsuranceNUI(insuranceData)
    end

    if FrameWork == "esx" then
        ESX.TriggerServerCallback('muhaddil_insurances:insurance:getInsurance', function(data)
            showBuyNUI(data)
        end, playerId)
    elseif FrameWork == "qb" then
        QBCore.Functions.TriggerCallback('muhaddil_insurances:insurance:getInsurance', function(data)
            showBuyNUI(data)
        end, playerId)
    end
end

-- /checkinsurance command: ambulance-only menu for checking and revoking player insurance
RegisterCommand('checkinsurance', function()
    openUnifiedMenu()
end)

-- /showcard command: lets any player with active insurance show their card to a nearby player
RegisterCommand('showcard', function()
    local playerId = GetPlayerServerId(PlayerId())

    local function handleData(insuranceData)
        if not insuranceData then
            Notify('Insurance', locale('no_current_insurance'), Config.NotificationDuration, 'error')
            return
        end

        local nearby = lib.getNearbyPlayers(GetEntityCoords(PlayerPedId()), 5.0, false)
        if not nearby or #nearby == 0 then
            Notify('Insurance', locale('no_nearby_players'), Config.NotificationDuration, 'error')
            return
        end

        local playerList = {}
        for _, p in ipairs(nearby) do
            local sid      = GetPlayerServerId(p.id)
            local nameData = lib.callback.await('getPlayerNameInGame', false, sid)
            local dist     = math.floor(#(GetEntityCoords(PlayerPedId()) - GetEntityCoords(GetPlayerPed(p.id))))
            table.insert(playerList, {
                title       = (nameData and nameData.firstname or 'Player') .. ' ' .. (nameData and nameData.lastname or ''),
                description = dist .. 'm away',
                value       = sid
            })
        end

        local sel = lib.inputDialog('Show Card To', {
            { type = 'select', label = 'Select Player', options = playerList, required = true }
        })
        if not sel or not sel[1] then return end
        TriggerServerEvent('muhaddil_insurances:showCardToPlayer', sel[1], playerId)
    end

    if FrameWork == "esx" then
        ESX.TriggerServerCallback('muhaddil_insurances:insurance:getInsurance', handleData, playerId)
    elseif FrameWork == "qb" then
        QBCore.Functions.TriggerCallback('muhaddil_insurances:insurance:getInsurance', handleData, playerId)
    end
end)

-- Ped Spawning Logic + ox_target interaction (placed here so openUnifiedMenu is defined)
Citizen.CreateThread(function()
    if not Config.EnableInsurancePed then return end

    local pos = Config.InsurancePedLocation

    RequestModel(Config.PedModel)
    while not HasModelLoaded(Config.PedModel) do
        Wait(0)
    end

    local ped = CreatePed(4, GetHashKey(Config.PedModel),
        pos.x, pos.y, pos.z - 1.0, pos.w, false, true)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    SetModelAsNoLongerNeeded(Config.PedModel)

    exports.ox_target:addLocalEntity(ped, {
        {
            name     = 'insurance_buy',
            icon     = Config.TargetIcon,
            label    = Config.ZoneLabel or 'Medical Insurance',
            distance = Config.TargetDistance,
            onSelect = function()
                openBuyMenu()
            end
        }
    })

    if Config.ShowBlip then
        local blip = AddBlipForCoord(pos.x, pos.y, pos.z)
        SetBlipSprite(blip, Config.BlipSprite)
        SetBlipAsShortRange(blip, true)
        SetBlipScale(blip, Config.BlipScale)
        SetBlipColour(blip, Config.BlipColour)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.BlipLabel)
        EndTextCommandSetBlipName(blip)
    end
end)

-- ============================================================
-- ox_lib Insurance Menu (replaces NUI)
-- ============================================================

-- Helper: resolve friendly label from insurance type key
local function getInsuranceLabel(typeKey)
    if not typeKey then return 'Unknown' end
    local cfg = Config.InsuranceTypes[typeKey:lower()]
    return cfg and cfg.label or typeKey
end

-- Helper: format money with commas
local function formatMoney(amount)
    local formatted = tostring(amount)
    local k
    while true do
        formatted, k = formatted:gsub("^(-?%%d+)(%%d%%d%%d)", '%1,%2')
        if k == 0 then break end
    end
    return formatted
end

function OpenInsuranceNUI(insuranceData)
    local options = {}

    -- Show current insurance status if active
    if insuranceData and insuranceData.type then
        local daysLeft = math.ceil((insuranceData.timeRemaining or 0) / 86400)
        table.insert(options, {
            title    = 'Current Insurance: ' .. getInsuranceLabel(insuranceData.type),
            description = daysLeft .. ' day(s) remaining',
            icon     = 'shield-halved',
            iconColor = '#4ade80',
            disabled = true,
        })

        -- Renewal option
        if Config.AllowRenewal and daysLeft <= (Config.RenewalMinDaysLeft or 3) then
            for typeKey, typeData in pairs(Config.InsuranceTypes) do
                table.insert(options, {
                    title    = 'Renew: ' .. typeData.label,
                    description = string.format('₹%s for %d days', formatMoney(typeData.price), typeData.duration),
                    icon     = 'rotate',
                    iconColor = '#60a5fa',
                    onSelect = function()
                        local confirm = lib.alertDialog({
                            header  = 'Renew Insurance',
                            content = string.format('Renew **%s** insurance for **₹%s** (%d days)?', typeData.label, formatMoney(typeData.price), typeData.duration),
                            centered = true,
                            cancel  = true,
                        })
                        if confirm == 'confirm' then
                            local accountType = Config.Account
                            TriggerServerEvent('muhaddil_insurances:insurance:renew', {
                                type = typeKey,
                                duration = typeData.duration,
                                price = typeData.price
                            }, accountType)
                        end
                    end
                })
            end
        end
    else
        table.insert(options, {
            title    = 'No Active Insurance',
            description = 'Purchase a plan below',
            icon     = 'circle-exclamation',
            iconColor = '#f87171',
            disabled = true,
        })
    end

    -- Available plans to buy
    for typeKey, typeData in pairs(Config.InsuranceTypes) do
        table.insert(options, {
            title    = typeData.label .. ' Plan',
            description = string.format('₹%s  |  %d days coverage', formatMoney(typeData.price), typeData.duration),
            icon     = 'cart-shopping',
            iconColor = '#a78bfa',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header  = 'Purchase Insurance',
                    content = string.format(
                        'Buy **%s** insurance?\n\n'
                        .. 'Price: ₹%s\n'
                        .. 'Duration: %d days',
                        typeData.label, formatMoney(typeData.price), typeData.duration
                    ),
                    centered = true,
                    cancel  = true,
                })
                if confirm == 'confirm' then
                    local accountType = Config.Account
                    TriggerServerEvent('muhaddil_insurances:insurance:buy', {
                        type = typeKey,
                        duration = typeData.duration,
                        price = typeData.price
                    }, accountType)
                end
            end
        })
    end

    lib.registerContext({
        id      = 'insurance_buy_menu',
        title   = 'Medical Insurance',
        icon    = 'hospital',
        options = options
    })
    lib.showContext('insurance_buy_menu')
end

-- Export implementation
exports("hasValidInsurance", function(playerId)
    local promise = promise.new()

    if not playerId or playerId == PlayerId() then
        playerId = GetPlayerServerId(PlayerId())
    end

    TriggerServerEvent('muhaddil_insurance:checkInsuranceExport', playerId)

    local handler = RegisterNetEvent('muhaddil_insurance:insuranceResult', function(result)
        promise:resolve(result)
    end)

    local result = Citizen.Await(promise)
    RemoveEventHandler(handler)
    return result
end)

-- /myinsurance command: shows the player their own insurance status
RegisterCommand('myinsurance', function()
    local playerId = GetPlayerServerId(PlayerId())

    local function handleInsuranceData(insuranceData)
        if not insuranceData then
            Notify('Insurance', locale('no_current_insurance'), Config.NotificationDuration, 'error')
            return
        end

        local daysLeft = math.floor(insuranceData.timeRemaining / 86400)
        local hoursLeft = math.floor((insuranceData.timeRemaining % 86400) / 3600)

        lib.alertDialog({
            header  = 'My Insurance',
            content = string.format(
                '**Plan:** %s\n'
                .. '**Time Remaining:** %d day(s), %d hour(s)',
                getInsuranceLabel(insuranceData.type),
                daysLeft,
                hoursLeft
            ),
            centered = true,
        })
    end

    if FrameWork == "esx" then
        ESX.TriggerServerCallback('muhaddil_insurances:insurance:getInsurance', function(insuranceData)
            handleInsuranceData(insuranceData)
        end, playerId)
    elseif FrameWork == "qb" then
        QBCore.Functions.TriggerCallback('muhaddil_insurances:insurance:getInsurance', function(insuranceData)
            handleInsuranceData(insuranceData)
        end, playerId)
    end
end)

-- Show insurance card via NUI (triggered after purchase or from menu)
local isCardVisible = false

local function showInsuranceCard(cardData)
    SendNUIMessage({ action = 'showInsuranceCard', data = cardData })
    SetNuiFocus(false, false)
    isCardVisible = true

    CreateThread(function()
        while isCardVisible do
            -- 194 = Backspace, 200 = Escape
            if IsControlJustPressed(0, 194) or IsControlJustPressed(0, 200) then
                SendNUIMessage({ action = 'hideInsuranceCard' })
                isCardVisible = false
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('muhaddil_insurances:showInsuranceCard')
AddEventHandler('muhaddil_insurances:showInsuranceCard', function(cardData)
    showInsuranceCard(cardData)
end)

RegisterNetEvent('muhaddil_insurances:receiveShownCard')
AddEventHandler('muhaddil_insurances:receiveShownCard', function(cardData)
    showInsuranceCard(cardData)
end)

-- NUI callback to close the card
RegisterNUICallback('closeInsuranceCard', function(data, cb)
    SendNUIMessage({ action = 'hideInsuranceCard' })
    isCardVisible = false
    cb('ok')
end)

-- Use insurance card item from inventory
RegisterNetEvent('muhaddil_insurances:useInsuranceCard')
AddEventHandler('muhaddil_insurances:useInsuranceCard', function()
    local playerId = GetPlayerServerId(PlayerId())

    local function handleItem(insuranceData)
        if not insuranceData then
            Notify('Insurance', locale('no_current_insurance'), Config.NotificationDuration, 'error')
            return
        end

        local options = {
            {
                title       = 'View My Card',
                description = 'Display your insurance card',
                icon        = 'fa-solid fa-id-card',
                onSelect    = function()
                    local cardData = lib.callback.await('muhaddil_insurances:getCardData', false)
                    if cardData then
                        cardData.insuranceType = getInsuranceLabel(insuranceData.type)
                        cardData.startDate     = insuranceData.expiration - insuranceData.timeRemaining
                        cardData.endDate       = insuranceData.expiration
                        showInsuranceCard(cardData)
                    end
                end
            },
            {
                title       = 'Show Card to Nearby Player',
                description = 'Present your card to someone within 5m',
                icon        = 'fa-solid fa-share-from-square',
                onSelect    = function()
                    local nearby = lib.getNearbyPlayers(GetEntityCoords(PlayerPedId()), 5.0, false)
                    if not nearby or #nearby == 0 then
                        Notify('Insurance', locale('no_nearby_players'), Config.NotificationDuration, 'error')
                        return
                    end

                    local playerList = {}
                    for _, p in ipairs(nearby) do
                        local sid      = GetPlayerServerId(p.id)
                        local nameData = lib.callback.await('getPlayerNameInGame', false, sid)
                        local dist     = math.floor(#(GetEntityCoords(PlayerPedId()) - GetEntityCoords(GetPlayerPed(p.id))))
                        table.insert(playerList, {
                            title       = (nameData and nameData.firstname or 'Player') .. ' ' .. (nameData and nameData.lastname or ''),
                            description = dist .. 'm away',
                            value       = sid
                        })
                    end

                    local sel = lib.inputDialog('Show Card To', {
                        { type = 'select', label = 'Select Player', options = playerList, required = true }
                    })
                    if not sel or not sel[1] then return end
                    TriggerServerEvent('muhaddil_insurances:showCardToPlayer', sel[1], playerId)
                end
            }
        }

        lib.registerContext({ id = 'insurance_card_use', title = 'Insurance Card', options = options })
        lib.showContext('insurance_card_use')
    end

    if FrameWork == "esx" then
        ESX.TriggerServerCallback('muhaddil_insurances:insurance:getInsurance', handleItem, playerId)
    elseif FrameWork == "qb" then
        QBCore.Functions.TriggerCallback('muhaddil_insurances:insurance:getInsurance', handleItem, playerId)
    end
end)
