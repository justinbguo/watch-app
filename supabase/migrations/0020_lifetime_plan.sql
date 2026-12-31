-- Add the Lifetime plan. Paid access stays unlimited; a refund or revoke drops it.

alter table public.entitlements
  drop constraint if exists entitlements_plan_check;

alter table public.entitlements
  add constraint entitlements_plan_check
  check (plan in ('free', 'standard_monthly', 'standard_annual', 'premium_annual', 'lifetime'));
