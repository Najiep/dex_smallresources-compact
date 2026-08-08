Config = Config or {}

-- Infrastructure-only bootstrap configuration.
-- Gameplay tuning for Status and Stress lives in MySQL and is managed through /dexmodules.
Config.AdminCommand = 'dexmodules'
Config.AdminAce = 'dex.smallresources.admin'
Config.AuditLimit = 50
Config.StatusMax = 1000000
Config.Database = {
    modulesTable = 'dex_smallresources_modules',
    auditTable = 'dex_smallresources_audit'
}
