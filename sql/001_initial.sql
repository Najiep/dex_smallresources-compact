CREATE TABLE IF NOT EXISTS `dex_smallresources_modules` (
    `module_key` VARCHAR(32) NOT NULL,
    `enabled` TINYINT(1) NOT NULL DEFAULT 1,
    `config` LONGTEXT NOT NULL,
    `revision` INT UNSIGNED NOT NULL DEFAULT 1,
    `updated_by` VARCHAR(100) NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`module_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `dex_smallresources_audit` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `module_key` VARCHAR(32) NOT NULL,
    `action` VARCHAR(32) NOT NULL,
    `old_enabled` TINYINT(1) NULL,
    `new_enabled` TINYINT(1) NULL,
    `old_config` LONGTEXT NULL,
    `new_config` LONGTEXT NULL,
    `changed_by` VARCHAR(100) NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_dex_module` (`module_key`),
    INDEX `idx_dex_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- dex_smallresources also checks this column at startup and creates it when absent.
-- If you prefer manual schema management, the canonical ESX Status column is:
-- ALTER TABLE `users` ADD COLUMN `status` LONGTEXT NULL;
