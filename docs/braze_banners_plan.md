# Braze Banners support and app language

## Problem

The almentor app is adding a Braze Banner (an HTML ribbon built in the Braze editor) at the top of Home, in the `global_top_ribbon` placement. Marketing wants it in the user's app language, and the creative has a ✕ that dismisses it. The module can't support that today:

- `BrazeSdk` has no way to fetch banners. Braze never fetches them until the app asks once.
- The app would need `braze_plugin` in its own pubspec to render `BrazeBannerView`, and keep its version in step with this package.
- `braze_plugin` 19 has no `onDismiss` on `BrazeBannerView`, so the app can't collapse the slot when the user taps ✕.
- Braze only learns the language from `logUser`, which skips guests and runs before the user may change the language in Profile. Braze sends queued data in batches, so a language change can reach the server after the next banner fetch.

## Scope

1. `pubspec.yaml`: bump `braze_plugin` from `^19.0.0` to `^20.0.0` (first version with `BrazeBannerView.onDismiss`), and the package version from 0.2.0 to 0.2.1.
2. `lib/analytics_sdks/braze/braze_sdk.dart`:
   - Re-export `BrazeBannerView` and `BrazeBannerDismissEvent` from `braze_plugin`, so the app renders banners without depending on `braze_plugin` itself.
   - `BrazeSdk.requestBannersRefresh(List<String> placementIds)`: fetches the banners for those placements.
   - `BrazeSdk.setAppLanguage(String languageCode)`: sets Braze's standard `language` field and the `user_lang` custom attribute to `'ar'` or `'en'`.
   - `BrazeSdk.requestImmediateDataFlush()`: sends queued data to Braze now.
3. `test/braze_sdk_test.dart`: method-channel tests for the three methods.

No change to `AlmentorAnalyticsModule`, `EventName`, `MetaEvent`, `UserData`, `logUser` or the Firebase, Mixpanel and Meta wrappers.

## Approach

Each new method is a thin static wrapper over the `BrazePlugin` instance, like the rest of `BrazeSdk`. They use `_braze?.` so a call before `initBraze` (or on a build where Braze didn't initialise) is a no-op, not a crash.

- **Banner refresh.** One call starts banners for the session; after it, Braze refreshes them on each new session and on `changeUser`. Each call spends one of the SDK's refresh tokens (5 per session, 1 back every 180 s), so the app calls it once per launch, not on every language change.
- **App language.** `setAppLanguage` writes the code to both fields so Braze messages can personalise on either: `language` drives Braze's built-in translations, and `user_lang` is a plain custom attribute that Liquid and segment filters can read.
- **Flush.** After `setAppLanguage` the app calls `requestImmediateDataFlush`. This only asks the SDK to send its queue now instead of at the next batch: it returns nothing, doesn't report completion, and doesn't wait for Braze to apply the change to the server-side profile, which is what banner translations read. So it shortens the delay but doesn't guarantee the order, and the next banner fetch may still use the old language. There is no verified way to wait for it: in the app, delaying the launch fetch by 3 s and 10 s after the upload didn't help on a fresh install. So the plan promises no session for the switch: a later fetch (Braze's own one at a new session or `changeUser`, or the next launch's refresh) shows the new language once Braze has applied the queued update. On the Android emulator that was the second session, but that's an observation, not a guarantee.
- **Re-export.** `export ... show BrazeBannerView, BrazeBannerDismissEvent` exposes only the two banner types, not the whole plugin.

`braze_plugin` 20 requires Xcode 26 or later for iOS builds.

## Affected SDKs, names and attributes

| SDK | Change | What it receives |
| --- | --- | --- |
| Braze | Yes | `requestBannersRefresh(['global_top_ribbon'])`; `setLanguage('ar' \| 'en')`; custom attribute `user_lang` = `'ar'` \| `'en'`; an immediate flush |
| Firebase Analytics | No | — |
| Mixpanel | No | — |
| Meta App Events | No | — |

No events are added or renamed. No personal data is sent: only a language code and a placement ID.

## Who it is sent for

- **Guests, Consumer and Business users.** The app calls `setAppLanguage` after `init` for everyone, guests included, and again after `logUser` (an identified profile doesn't inherit the anonymous one's attributes). Whether the banner shows is decided in the app (`BrazeHomeBanner.isShownFor`: guests and B2C, not B2B), not here.
- **Prod and non-prod builds.** Braze sends to the API key and endpoint configured natively for the build, as today.

## Impact on the app

- **Public API:** three new static methods on `BrazeSdk` and two re-exported types. Nothing removed or renamed, so no existing call site breaks.
- **Dependency:** while this PR is open, mobile-almentor's `feature/braze_banners` pins `ref: feature/braze_banners`; it moves back to `master` once this merges. The bump to `braze_plugin` 20 reaches the app with it, so the app's iOS builds need Xcode 26+, and its iOS pods need `pod update BrazeKit BrazeUI BrazeLocation`.
- **Call sites, in mobile-almentor (`feature/braze_banners`):**
  - `lib/main.dart`: after `AlmentorAnalyticsModule.instance.init`, `setAppLanguage`, `requestImmediateDataFlush`, then `requestBannersRefresh([BrazeHomeBanner.placementId])`.
  - `lib/new/views/auth/splash_screen.dart` and `user_info_cubit.dart`: `setAppLanguage` after `logUser`. Order at login: `logUser` calls `changeUser` and then `setLanguage`. Braze refreshes banners on `changeUser` by itself, so that fetch can run before either language write reaches the identified profile, and it uses the language the profile already had (for a returning user, the one written at their last launch or login). The app adds no refresh after `setAppLanguage`: refreshes are rate-limited, the same banner isn't redrawn without forcing it (an extra impression), and the language may still not have reached Braze (see **Flush**). A language that is new to that profile shows at a later fetch, once Braze has applied it (see **Flush**).
  - `lib/features/profile/presentation/pages/profile_screen.dart`: `setAppLanguage` + `requestImmediateDataFlush` on a language change (no refetch; the ribbon switches language at a later fetch, once Braze has applied the update; see **Flush**).
  - `lib/features/home/presentation/widgets/braze_home_banner.dart`: renders `BrazeBannerView` with `onHeightChanged` and `onDismiss`.

## Test plan

- `flutter test test/braze_sdk_test.dart`, with a mock `braze_plugin` method channel:
  - `setAppLanguage('ar')` and `setAppLanguage('en')` send `setLanguage` then `setStringCustomUserAttribute` with `user_lang`.
  - `requestImmediateDataFlush` sends `requestImmediateDataFlush`.
  - `requestBannersRefresh(['global_top_ribbon'])` sends `requestBannersRefresh` with those placement IDs.
- `flutter analyze` passes.
- In the app, on iOS and Android: the `global_top_ribbon` banner shows on Home for a guest and a B2C user, in the app language at a later launch once Braze has applied it (the second session on the Android emulator; the first launch of a fresh install shows the campaign's default content); ✕ collapses it; in the Braze dashboard the profile shows `language` and `user_lang` after a language change in Profile.

## Out of scope

- Other banner placements, and banners anywhere but Home.
- Retrying or scheduling banner refreshes; Braze refreshes them per session.
- Changing `logUser`'s `language` handling.
- Content Cards and in-app messages.
