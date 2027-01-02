# Staging and TestFlight

The goal is a usable build on a real phone each day there are meaningful changes. This is a repeatable human-run procedure, not an automated production deployment or evidence that release blockers are resolved. Agents may prepare a candidate and verification evidence. A human owns signing/account decisions, uploads, production changes, and App Store submission.

## Prepare a candidate

1. Use a clean, reviewed integration commit. Record its SHA, app version/build, backend revision/environment, test evidence, and remaining limitations in the release notes or PR.
2. Run iOS unit/schema tests and the release UI suite: `.cursor/skills/verify-watch-app/scripts/run-ui-tests.sh --all`. Inspect exported screenshots and complete the `DESIGN.md` critique. For backend changes, run `make check SCOPE=backend` and the local integration suite after coordinating its reset. Admin changes also need `make check SCOPE=admin`.
3. Resolve release configuration and capabilities for that candidate. `SupabaseConfiguration` must receive the intended server URL and public anon key in the installed Release build; launch environment variables and Debug-only configuration are not sufficient. Do not ship AI keys or service-role credentials. Verify this from a normal on-device launch outside Xcode.
4. Confirm real sign-in, restore/purchase entitlement updates, account deletion, report/block, and the photo-to-result flow against the intended test backend. Fixture and StoreKit configuration results alone are not proof of those integrations.

Known items to verify before distribution: replace the local Apple sign-in stand-in, configure App Store products/webhooks, remove or finish promised price alerts, replace placeholder brand/rating claims, and finish pricing/privacy disclosures. See `docs/onboarding.md`, `docs/backend.md`, and decisions 0060, 0062, 0064, 0077 and 0080. Reassess these against the candidate; this document does not mark them complete.

## Staging backend

The existing one-command entry point is:

```bash
./supabase/scripts/deploy-staging.sh .env.staging
```

Before running it, the deployment owner verifies the configured project reference and any database URL belong to the intended staging project. The existing script trusts its inputs; its name is not a production guard. It applies migrations/seed, configures secrets and functions, and checks health. Keep `.env.staging` local and never paste its secrets into a PR or log. Coordinate staging ownership so another task does not deploy over the candidate during verification. Never point it at production.

After deployment, run the real-phone scan/save/sync and entitlement journeys for the candidate. Record the tested backend revision; a health response alone does not prove those workflows.

## Human-run TestFlight upload

Use an Apple Developer Program team with distribution access and the matching App Store Connect app. Check signing, bundle ID, version/build, and Release configuration in `project.yml`; regenerate the project after source/settings changes. Do not hand-edit the generated project.

In Xcode, select the `WatchApp` scheme and an iOS device destination, then **Product → Archive**. In Organizer, select the archive and **Distribute App**, choosing the appropriate App Store Connect/TestFlight distribution option. A human completes signing and upload, waits for processing, selects the intended testers, and supplies test notes. Follow [Apple's distribution guide](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/).

Install that build through TestFlight on a real phone. Test first launch and an update from the preceding build, camera permission/capture, identification, paid pricing, save, restore, and account flows. Include a cold launch disconnected from Xcode and an offline launch. Record failures against that exact build; keep incomplete functionality clear in test notes and do not submit it for public release.

Production deployment, production data changes, and App Store submission remain separate human actions.
