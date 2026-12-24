-- =====================================================================
-- 01_Create_Schemas.sql   (Phase 2)
-- Creates the three logical layers. In MySQL a "schema" and a "database"
-- are the same thing.
--   marketplace_raw        original CSV data, nothing changed
--   marketplace_staging    cleaned, typed, validated (Phase 3)
--   marketplace_analytics  star schema for reporting (Phase 4)
-- Safe to re-run: IF NOT EXISTS never deletes anything.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS marketplace_raw
    DEFAULT CHARACTER SET utf8mb4;

CREATE DATABASE IF NOT EXISTS marketplace_staging
    DEFAULT CHARACTER SET utf8mb4;

CREATE DATABASE IF NOT EXISTS marketplace_analytics
    DEFAULT CHARACTER SET utf8mb4;

SHOW DATABASES LIKE 'marketplace%';
