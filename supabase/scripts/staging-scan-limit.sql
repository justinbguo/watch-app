-- Staging only. Testers on staging are anonymous test accounts and need more scans.
-- Run by deploy-staging.sh after the seed. Production keeps the values from migration 0013.
update private.ai_limit_settings set value = 500 where name = 'scan_free';
