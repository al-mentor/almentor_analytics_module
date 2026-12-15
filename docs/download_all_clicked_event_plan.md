# Add the `download_all_clicked` event

## Problem

The almentor app is adding a "Download all" item to the course page. It queues every lesson of a course for offline download in one tap, where today the learner taps each lesson. The product team wants to count those taps, separately from single-lesson downloads, to see whether the feature increases offline use. The module has no event for it, and the legacy `courseDownloadInitiatedEvent` belongs to the old download system, so reusing it would mix new and legacy taps on the dashboards.

## Scope

1. Add one `EventName` value, `downloadAllClickedEvent`, under `/// Downloads` in `lib/events_name.dart`.
2. Add one test to `test/event_name_mapper_test.dart` that pins its wire name.

There is no change to `AlmentorAnalyticsModule`, the SDK wrappers, `MetaEvent`, `UserData` or any public method.

## Approach

`submitEvent` sends every `EventName` through `convertToSnakeCase` (`lib/event_name_mapper.dart`), which turns camel case into snake case and strips `_event`. So no mapping code is needed: the new value is sent as `download_all_clicked`.

The value is placed right after `downloadsErrorEvent`, the last download event. Nothing switches over every `EventName` value, in this package or in the app, so adding a value breaks no `switch`. No existing value is renamed or removed, so no live event changes.

## Event name and parameters, per SDK

The wire name is `download_all_clicked` (20 characters). It is letters and underscores, starts with a letter, has no reserved prefix, and no existing `EventName` converts to it.

The app sends it through `AnalyticsSubmitter` with its defaults: Firebase on, Mixpanel on, Braze off. Parameters, built by the app's `DownloadAnalyticsHelper.downloadAllClicked` (in mobile-almentor, not in this repo):

| Parameter | Type | Example | Notes |
| --- | --- | --- | --- |
| `course_id` | String | `"1717"` | `"unknown"` when missing, as in the other download events |
| `number_of_lessons` | int | `12` | Lessons queued by this tap |
| `download_quality` | String | `"720"`, `"auto"` | The user's download-quality setting |
| `download_network` | String | `"WIFI"`, `"Data"` | Connection at tap time |
| `enrollment_type` | String | course enrollment label | Dropped by `submitEvent`'s null filter when the course has none |

| SDK | Receives | Name | Parameters |
| --- | --- | --- | --- |
| Firebase Analytics | Yes | `download_all_clicked` | All five; values are `String` or `num`, at most 5 of the 25 allowed, each name under 40 characters |
| Mixpanel | Yes | `download_all_clicked` | All five, as properties |
| Braze | No | — | The app passes `allowBrazeEvent: false` (its default) |
| Meta App Events | No | — | Not a `MetaEvent`; `submitMetaEvent` is not called |

No personal data is sent: only ids, a count and settings.

## Who it is sent for

- **Consumer and Business users alike.** Firebase and Mixpanel are not gated by user type in `submitEvent`; only Braze is, and Braze is off for this event.
- **Prod and non-prod builds.** Firebase sends to the build's own Firebase project. Mixpanel sends to the prod or non-prod project, depending on the `prod` flag given to `init` (`MixPanelSdk.initMixpanelSdk`).

## Impact on the app

- **Public API:** one new enum value, nothing else.
- **Dependency:** the app depends on this repo's `master` with `ref: HEAD`. It picks the value up on its next `flutter pub upgrade almentor_analytics_module`, which moves `resolved-ref` in the app's `pubspec.lock`.
- **Call site to add, in mobile-almentor:** `DownloadAnalyticsHelper.downloadAllClicked` in `lib/features/course_details_revamp/download/helpers/download_analytics_helper.dart`. The course page's "Download all" menu calls it once per queued batch, just before the lessons are queued. No existing app call site changes.

## Test plan

- `flutter test test/event_name_mapper_test.dart`: the new case asserts `EventName.downloadAllClickedEvent.convertToSnakeCase == 'download_all_clicked'`, next to the existing wire-name guards.
- `flutter analyze` passes.
- After the app bump: the app's `download_analytics_helper_test.dart` checks the five parameters, and a debug build shows `download_all_clicked` in Firebase DebugView and in the non-prod Mixpanel project.

## Out of scope

- Any event for single-lesson downloads. The app marks those with a `source` parameter (`single` or `batch`) on the existing download events, which needs no change here.
- Braze and Meta delivery for this event.
- Retiring `courseDownloadInitiatedEvent`; the legacy download system still sends it.
