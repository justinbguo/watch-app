-- The scan decides once whether a failed photo may wait for the sweep. The picture function
-- read the same setting by itself, and deleted a photo the scan had meant to keep.
alter table public.watch_scans add column keeps_failed_photo boolean not null default false;
