# 0001. Start on Supabase for backend

Date: 2026-12-20

## Status

Accepted

## Context

The product brief left backend open: Supabase (original outline) or Cloudflare (AI App Playbook default). The first client is a SwiftUI iOS app. The MVP needs auth, a relational collection/wishlist/social schema, photo storage, and server-side AI identification.

## Decision

Start on **Supabase**: Postgres, Auth, Storage, and Edge Functions.

Keep every database, auth, and storage call behind thin service boundaries (`SupabaseService` on iOS; Edge Functions for privileged work). Clients never hold the service role key. Schema changes land as SQL migrations with Row Level Security.

## Consequences

- Faster path to Auth, Storage, and RLS for a solo iOS build.
- Playbook Cloudflare defaults (Workers, D1, R2, Better Auth) are out of scope until a later decision.
- A future migration stays localized if UI code talks to protocols rather than the Supabase SDK directly.
- Edge Functions own AI keys, Superwall webhook verification, and entitlement writes.
