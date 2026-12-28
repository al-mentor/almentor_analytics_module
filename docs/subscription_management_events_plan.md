# Add the subscription management events

## Problem

The almentor app is adding a "My subscription" page, opened from a new row in Settings. It shows the learner's plan and billing source, and lets them manage the subscription in the store, resubscribe or contact support. The product team wants to know how many learners open it, what they do there and how often it fails to load. The module has no events for this.

## Scope

1. Add seven `EventName` values under a `/// Subscription management` comment at the end of `lib/events_name.dart`.
2. Add one test per value to `test/event_name_mapper_test.dart` that pins its wire name.

There is no change to `AlmentorAnalyticsModule`, `event_name_mapper.dart`, the SDK wrappers, `MetaEvent`, `UserData` or any public method.

## Approach

`submitEvent` sends every `EventName` through `convertToSnakeCase` (`lib/event_name_mapper.dart`), which turns camel case into snake case and strips `_event`. No mapping code is needed. No existing value is renamed or removed, so no live event changes.

## Event names

| Enum value | Wire name | Length | Sent when |
| --- | --- | --- | --- |
| `settingsMySubscriptionTappedEvent` | `settings_my_subscription_tapped` | 31 | The Settings row is tapped |
| `subscriptionManagementViewedEvent` | `subscription_management_viewed` | 30 | Once per visit, with the first case shown after loading |
| `subscriptionStoreActionTappedEvent` | `subscription_store_action_tapped` | 32 | A store button is tapped: manage, renew or update payment |
| `subscriptionResubscribeTappedEvent` | `subscription_resubscribe_tapped` | 31 | Resubscribe is tapped on an ended subscription |
| `subscriptionContactSupportTappedEvent` | `subscription_contact_support_tapped` | 35 | Contact support is tapped |
| `subscriptionLoadFailedEvent` | `subscription_load_failed` | 24 | The page's load fails, or returns a status the app does not know. Never for a 404 |
| `subscriptionRetryTappedEvent` | `subscription_retry_tapped` | 25 | Try again is tapped after a failed load |

All are within Firebase's 40 characters, use only letters and underscores, start with a letter and have no reserved prefix. No other `EventName` converts to any of them.

## Parameters

Built by the app (in mobile-almentor, not in this repo). `submitEvent` drops null values.

| Event | Parameter | Type | Values |
| --- | --- | --- | --- |
| `settings_my_subscription_tapped` | `is_subscribed` | bool | `true` for a loaded subscription that has not ended or expired, otherwise `false`. See "Known gap" |
| `subscription_management_viewed` | `state` | String | `this_store_active`, `this_store_cancelled`, `this_store_payment_issue`, `store_ended`, `other_store`, `web`, `integration_partner`, `non_store_ended` |
| | `billing_source` | String | `app_store`, `google_play`, `web`, `unknown`, or the partner's name in lower case, e.g. `eand` |
| | `payment_method` | int | The backend's raw code, e.g. `11`. Dropped when missing |
| | `status` | String | The backend's subscription status |
| | `plan` | String | The plan's analytics name |
| | `period` | String | `month`, `quarter`, `year`, or the number of days, e.g. `"45"` |
| `subscription_store_action_tapped` | `action` | String | `manage`, `renew`, `update_payment` |
| | `billing_source` | String | `app_store` or `google_play` |
| `subscription_resubscribe_tapped` | `billing_source` | String | Same values as in the view event |
| `subscription_contact_support_tapped` | `state` | String | Same values as in the view event, or `unknown_status` |
| `subscription_load_failed` | `error_code` | String | HTTP status and title, e.g. `500 Internal Server Error`; the status alone, e.g. `503`; `no_response`; or `unknown_status` |
| `subscription_retry_tapped` | none | | |

No personal data is sent: no name, email, phone or payment details. `payment_method` is a type code, not a card or account.

## Destinations, per SDK

The app sends all seven through its `AnalyticsSubmitter`. Each SDK receives the wire name and parameters above.

| SDK | Receives |
| --- | --- |
| Firebase Analytics | All seven (`allowFirebaseEvents` defaults to true) |
| Mixpanel | All seven (the app's `AnalyticsSubmitter` defaults `allowMixpanelEvent` to true) |
| Braze | Only `subscription_store_action_tapped` and `subscription_resubscribe_tapped`, as renewal and payment-recovery signals for win-back campaigns. The app passes `allowBrazeEvent: true` for these two |
| Meta App Events | None. These are not `MetaEvent` values |

### Known gap: `is_subscribed` in Firebase

`firebase_analytics` accepts only `String` or `num` parameter values, and asserts this. The app currently sends `is_subscribed` as a bool, so in debug builds the assertion fails and `settings_my_subscription_tapped` does not reach Firebase. Release builds skip the assertion, but a bool is still not a supported parameter type. Mixpanel is not affected. The fix belongs in the app: send a `String` or `num`. It needs no change in this PR.

## Who they are sent for

- **Consumer users.** The app hides the Settings row for B2B users, so they do not reach the page. In this module, `submitEvent` gates only Braze by user type (`Consumer` only); Firebase and Mixpanel have no such gate.
- **Feature flag.** The app shows the row only when the Remote Config flag `enableSubscriptionManagement` is on. It is off by default.
- **Prod and non-prod builds.** Firebase sends to the build's own Firebase project. Mixpanel sends to the prod or non-prod project, depending on the `prod` flag given to `init`. Braze ignores that flag: its destination is the API key built into the app's native code, chosen by flavor. The `preprod` flavor uses different Braze API keys from `prod` on both platforms, so its events go to the preprod Braze apps:
  - Android: `com_braze_api_key` in `android/app/src/preprod/res/values/braze.xml`, which overrides the prod key in `src/main`. The `prod` flavor has its own `src/prod/res/values/braze.xml`.
  - iOS: `brazeApiKey` in `ios/Runner/AppDelegate.swift`, chosen by `#if PROD`. The `*-prod` build configurations define `PROD`; the `*-preprod` ones define `PREPROD` and get the preprod key.
  - A debug build of the `prod` flavor still sends to the prod Braze apps, so test with the `preprod` flavor.
  - The repo holds only the keys, not the Braze workspace names. The workspace that owns the preprod keys is confirmed in the Braze dashboard, as part of the test plan.

## Impact on the app

- **Public API:** seven new enum values, nothing else. No existing call site changes.
- **Dependency:** the app's `feature/subscription_management` branch points at this PR's branch, `feature/subscription_management_events`. After this PR merges, the app must move the ref back to `master` before its release.
- **Call sites, in mobile-almentor:** `setting_list_view.dart` sends the Settings row event. `MySubscriptionCubit` (`my_subscription_cubit.dart`) sends the other six.

## Test plan

- `flutter test test/event_name_mapper_test.dart`: one case per new value asserts its exact wire name.
- The full package suite passes.
- In the app, `my_subscription_cubit_test.dart` and `setting_list_view_test.dart` cover the events sent from each call site.
- Manual, with the flag on: check the events in the non-prod Mixpanel project and in Firebase DebugView.
- Manual, Braze, on a `preprod` build on both Android and iOS, signed in as a `Consumer` user:
  1. In the Braze dashboard, find the workspace whose app API keys match the preprod keys above, and check that it is not the prod workspace.
  2. Tap a store button, then Resubscribe on an account whose subscription has ended.
  3. Check that `subscription_store_action_tapped` (with `action` and `billing_source`) and `subscription_resubscribe_tapped` (with `billing_source`) arrive in that workspace for the test user, and that neither arrives in the prod workspace.
  4. Trigger the other five events, on an account with an active subscription:
     - With a proxy, make `/subscription-management/user/subscription-details` return a 500. Do this before a fresh app start: once a subscription is loaded, a failed reload is hidden and sends no event. Do not use airplane mode, which shows the offline screen instead.
     - Open Settings and tap My subscription: `settings_my_subscription_tapped`, then `subscription_load_failed`.
     - Remove the proxy rule and tap Try again: `subscription_retry_tapped`, then `subscription_management_viewed`.
     - Tap Contact support: `subscription_contact_support_tapped`.
  5. Check that each of these five arrives in the non-prod Mixpanel project for the test user. This proves the event was sent.
  6. Only then, check that none of the five arrives in Braze.

## Out of scope

- The My subscription page, its flag and its call sites, which ship in the app's own PR.
- Purchase events after Resubscribe. The app's existing purchase events cover those.
- Meta delivery for these events.
