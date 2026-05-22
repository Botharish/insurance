Config = {}

Config.NUILocale = 'en'
Config.UseOXLogger = false

Config.Locations = {
    ["insurances"] = {
        --vector4(296.4421, -591.3871, 43.2757, 65.5415),
        --vector4(356.5758, -593.0466, 28.7821, 249.4364),
    }
}

-- Insurance buying ped location (players interact via ox_target to buy)
Config.EnableInsurancePed    = true
Config.InsurancePedLocation  = vector4(-2273.7639, 351.7115, 180.6015, 19.3590)

Config.FrameWork = 'auto'
Config.ESXVer = 'new'
Config.UseOXNotifications = true
Config.UseOxTarget = true
Config.TargetName = ''
Config.TargetDistance = 7.0

Config.Account = 'money'

Config.OnlyAllowedJobs = false
Config.AllowedJobs = { "ambulance" }
Config.CheckInsuranceCommandJob = { "ambulance" }
Config.AdminJobs = { "admin", "superadmin", "ambulance" }

Config.PeriodicallyDeleteInsurance = 120

Config.TargetIcon = 'fa fa-clipboard'
Config.ZoneLabel = 'Medical Insurance'

Config.PedModel = "s_m_m_doctor_01"
Config.PedSpawnCheckInterval = 5000
Config.PedInteractionDistance = 2.0

Config.BlipLabel = 'Medical Insurance'
Config.ShowBlip = false
Config.BlipSprite = 408
Config.BlipScale = 0.8
Config.BlipColour = 0

Config.AccessDeniedTitle = 'Access Denied'
Config.AccessDeniedMessage = "You don't have the right job to access this feature."
Config.NotificationDuration = '5000'

Config.AutoRunSQL = true
Config.AutoVersionChecker = false

Config.EnableSellCommand = false
Config.CanSellInsuraceToHimself = true
Config.SellInsuraceRange = 5.0
Config.SellInsuraceMaxDays = 30
Config.ShowName = false
Config.SellCommandJobs = {
    ["ambulance"] = true,
}

Config.InsuranceTypes = {
    weekly   = { label = "Weekly",  price = 40000,  duration = 7  },
    biweekly = { label = "15 Days", price = 75000,  duration = 15 },
}

-- Physical insurance card item
-- ESX: add to items table -> INSERT INTO items (name, label, weight) VALUES ('insurance_card', 'Insurance Card', 100);
-- QB:  add to qb-core/shared/items.lua -> ['insurance_card'] = { name='insurance_card', label='Insurance Card', weight=100, type='item', image='insurance_card.png', unique=true, useable=true, shouldClose=true, combinable=nil, description='Medical Insurance Card' }
-- ox_inventory: add to data/items.lua -> ['insurance_card'] = { label='Insurance Card', weight=100, stack=false }
Config.InsuranceCardItem = 'insurance_card' -- item name in your inventory system
Config.GivePhysicalCard  = true             -- set false to disable giving the item

Config.PurchaseCooldown = 300
Config.ExpirationGracePeriod = 3600
Config.AllowRenewal = true
Config.RenewalMinDaysLeft = 3

Config.RevokeMinGrade = 21  -- minimum job grade required to revoke insurance

Config.WebhookChannels = {
    purchase = 'https://discord.com/api/webhooks/1503362295412035664/XUWF-mTa7BcAQSMb9gOsAw925AAiB45K2IUoIsOc2n_plIVWk9LOH41OI--CjVRWPL8o',   -- fired when a player buys insurance
    revoke   = 'https://discord.com/api/webhooks/1503362295412035664/XUWF-mTa7BcAQSMb9gOsAw925AAiB45K2IUoIsOc2n_plIVWk9LOH41OI--CjVRWPL8o',   -- fired when insurance is revoked (single or all)
    grant    = 'https://discord.com/api/webhooks/1503362528464343152/YjIOXquDt3DIZvP1DBbDDhm5DOLNLkpo5ih1RUCiiXFdJl0iW_UL6f-etnSrd_pZy4uf',   -- fired when insurance is granted by admin/command
    expired  = 'https://discord.com/api/webhooks/1503362528464343152/YjIOXquDt3DIZvP1DBbDDhm5DOLNLkpo5ih1RUCiiXFdJl0iW_UL6f-etnSrd_pZy4uf',   -- fired when insurance expires via cleanup
}

-- Webhook appearance
Config.WebhookUsername  = 'Medical Insurance'
Config.WebhookAvatarUrl = 'https://i.imgur.com/4yxGHnQ.png'
