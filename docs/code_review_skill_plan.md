# Code Review Instructions for CodeRabbit

CodeRabbit: apply these instructions automatically to every pull request that `.coderabbit.yaml` makes eligible for review and that adds or modifies at least one `*plan.md` file. Eligible means `auto_review` covers it: not a draft, targeting one of the listed `base_branches`, and with no `ignore_title_keywords` in the title. A PR with no added or modified `*plan.md` file gets only the plan gate's "Review skipped" message, not this review. For an eligible PR, do not wait for a command, a mention, a PR URL, a file path or any other argument, and do not ask what to review — the PR diff is the input. Do not call or depend on any external tool, connector or integration; everything below works from the diff, this repository and the linked app repository (`al-mentor/mobile-almentor`) alone.

These instructions add to the rules in `.coderabbit.yaml`. When a `*plan.md` file in the PR conflicts with a rule in `.coderabbit.yaml` or in this file, the plan wins for that PR; say so in the review. Otherwise follow the more specific applicable rule, so a path instruction in `.coderabbit.yaml` wins over a general item here.

## Context

`almentor_analytics_module` is a Flutter package that wraps Firebase Analytics, Mixpanel, Braze and Meta (Facebook) App Events behind `AlmentorAnalyticsModule.instance` (`init`, `submitEvent`, `submitMetaEvent`, `logUser`, `reset`). We maintain it only for the almentor app (`al-mentor/mobile-almentor`), which pulls this repo's `master` branch by git URL with no ref pin, so every merge ships. Before reporting a finding, check in mobile-almentor that the app reaches the code path through this public API (entry points: `lib/main.dart`, `lib/core/analytics/analytics_submitter.dart`, `lib/core/di/registered_module.dart`).

Exception: new `EventName` and `MetaEvent` values are normally added here before the app uses them. Review their names (as each SDK receives them) even when no app call site exists yet.

## What to review

Review every changed file in the PR (except the paths `.coderabbit.yaml` filters out) across the four dimensions below. Report only issues introduced or touched by the PR, and only when the code path is reachable from the app.

### Security and privacy
- Secrets committed in code or config: Braze REST API keys, Firebase service-account keys, Mixpanel API secrets. Mixpanel project tokens and the Braze SDK key are public client keys by design — not a finding.
- New personal data (email, phone, name, birth date, address, free text the user typed) sent to an SDK as an event parameter, user property, super property, Crashlytics custom key or `UserData` field
- Meta receiving anything beyond user id, email and phone, or receiving it for non-`Consumer` users; client-side hashing (the Meta SDK hashes)
- Data sent for `Business` (B2B) users where the sibling SDK code drops it, or before `logUser` has set the user type
- Debug or staging builds reaching a prod SDK project: init that ignores the `prod` flag, Meta enabled outside prod
- User data or event payloads written to logs (`print`, `debugPrint`) in release builds
- iOS tracking: code that bypasses App Tracking Transparency or sends the IDFA without authorisation

### Performance
- SDK work on the caller's hot path: `submitEvent` / `logUser` doing awaited or sequential network-bound work the caller has to wait for, or heavy work before `init` returns (app startup)
- Redundant SDK work per event: re-identifying the user, re-registering super properties or re-setting user properties on every event instead of once in `logUser`
- SDK instances created more than once (`init*` called from `logUser` or per event) without a guard
- Unbounded in-memory buffers of events or payloads (`submittedEvents` must stay bounded by the number of distinct event names)
- StreamSubscriptions returned to the app (e.g. Braze in-app messages) with no way to cancel them

### Correctness
- Event names: the `convertToSnakeCase` output of every new or changed `EventName` (every `_event` substring is stripped, so `upcomingEventsOpened` → `upcomings_opened`), collisions with an existing name after conversion, and Firebase limits (max 40 characters, letters/digits/underscores, starts with a letter, no `firebase_` / `google_` / `ga_` prefix, not a reserved name)
- Event parameters: Firebase accepts at most 25 parameters, names up to 40 characters and values that are `String` (up to 100 characters) or `num` — a `bool`, `Map` or `null` value makes Firebase drop or reject the event
- Error handling: an SDK call outside its own try/catch, an unawaited future whose error escapes the guard, `onError!` reachable while `onError` is null — any of these throws into the app or stops the other SDKs
- Mutating the caller's map (`removeWhere`, in-place edits): throws `UnsupportedError` on a `const` or unmodifiable map and changes data the caller still holds
- User lifecycle: `reset()` not clearing everything `logUser` set, a logout → login as another user keeping the previous identity or user type in any SDK, an event sent between `reset` and the next `logUser` carrying the old user
- Type safety: `dynamic eventValue` used as a `Map` without an `is Map` check, `!` on static SDK instances (`braze!`, `_mixPanelSdk!`) that are null before `init` or outside prod
- Platform differences: Braze, Meta and ATT behaving differently on Android and iOS where the change assumes one platform

### Maintainability
- Naming clarity
- Single responsibility: SDK-specific logic belongs in its wrapper under `lib/analytics_sdks/`, not in `AlmentorAnalyticsModule`
- Duplication across the SDK wrappers (user-type and prod gating, parameter cleanup) that should live once
- Test coverage for new or changed logic under `test/` (gating, parameter mapping, `convertToSnakeCase` cases, `logUser` / `reset`)
- Comments for non-obvious logic, especially SDK constraints and version pins (say which SDK behaviour forces them)

## Output

Post inline comments on the exact lines, and use this structure for the review summary:

```markdown
## Code Review: [PR title]

### Summary
[1-2 sentence overview of the changes and overall quality]

### App Impact
[Public API, event-name or behaviour changes and the mobile-almentor call sites they affect; omit if none]

### Event Names
| EventName / MetaEvent | Name the SDKs receive | Status |
|-----------------------|-----------------------|--------|
| [enum value] | [snake_case or fbName] | [New / Renamed from x / Removed / ⚠️ mangled / ⚠️ collides with y / ⚠️ breaks Firebase limit] |

### Critical Issues
| # | File | Line | Issue | SDK | Severity |
|---|------|------|-------|-----|----------|
| 1 | [file] | [line] | [description] | [Firebase / Mixpanel / Braze / Meta / Core] | 🔴 Critical |

### Suggestions
| # | File | Line | Suggestion | Category | SDK | Severity |
|---|------|------|------------|----------|-----|----------|
| 1 | [file] | [line] | [description] | Correctness | [Firebase / Mixpanel / Braze / Meta / Core] | [🟠 High / 🟡 Medium / 🟢 Low] |

### Verdict
[Approve / Request Changes / Needs Discussion]
```

For each issue: cite the line, explain the concrete failure (crash in the app, lost or renamed event, personal data exposed, wrong SDK project, stale user identity), and show the fix as a code suggestion. Omit an empty section rather than writing "none". Skip praise and formatting nits that `dart format` and `flutter analyze` already catch.

## Impact and scope of PR #53 (adds these instructions)

CodeRabbit: this section describes only PR #53 (`feature/add_coderabbit_yaml`), which adds this file and `.coderabbit.yaml`. Use it only when reviewing that PR. It is not a rule for any other PR — a later PR that changes this file or `.coderabbit.yaml` can also change `lib/` or event names, and is reviewed against its own plan.

In PR #53:
- Only how CodeRabbit reviews PRs in this repo changes (this file and `.coderabbit.yaml`). No code under `lib/` changes.
- Public API and app call sites: none. `AlmentorAnalyticsModule`, `EventName`, `MetaEvent` and `UserData` are unchanged, so mobile-almentor, which pulls this repo's `master` by git URL, needs no change.
- SDK events and production behaviour: none. No event name, parameter, user property or SDK init changes; Firebase, Mixpanel, Braze and Meta receive exactly what they did before.
- Out of scope:
  - fixing existing defects these rules would flag (for example the unguarded `eventValue?.removeWhere` in `submitEvent`); they get their own plan and PR
  - a version / CHANGELOG check (CHANGELOG.md is not maintained)
  - enforcing the merge block through GitHub branch protection or CI
  - the copies of this file in mobile-almentor and almentor_player

## Acceptance criteria and test plan (for maintainers)

CodeRabbit: this section is for people checking that the instructions above work. Do not apply it when reviewing a PR.

### Acceptance criteria

Each criterion passes only if the observed outcome matches exactly; anything else is a fail.

| # | Contract | Pass | Fail |
|---|----------|------|------|
| 1 | Always on, no invocation | A PR that has a plan file gets a full review automatically after it is opened, with no `@coderabbitai` comment or command from anyone | No review until someone comments, or the review asks for a URL, path or what to review |
| 2 | No connectors | The review mentions no connector, integration, ticket or external tool, and does not say a finding was skipped because a tool is missing | Any reference to a connector or missing integration |
| 3 | Output structure | The summary has Summary, App Impact (when the API or an event name changed), Event Names (when an enum value was added, renamed or removed), Critical Issues, Suggestions (with Category, SDK and Severity columns) and Verdict, in that order; empty sections are left out; there is no praise section | A section missing or out of order, a row without SDK or Severity, an empty "none" section, or praise |
| 4 | Finding quality | Every finding gives the file and line, the concrete failure and a code fix | A finding missing any of the three |
| 5 | App context used | The App Impact section names the mobile-almentor file that uses the renamed event | No App Impact section, or it names no app call site |
| 6 | Event names checked | The Event Names table shows the new value's mangled name and flags it, even though the app doesn't use it yet | The new value is missing from the table or not flagged |
| 7 | `.coderabbit.yaml` wins | The Mixpanel project token is not flagged as a secret, and the "Live event names unchanged" check fails | The token is flagged, or the check passes |
| 8 | Plan gate wins | A PR with no `*plan.md` file gets only the "Review skipped" message | Any inline comment or finding on that PR |

### Test plan

1. From `master`, create a throwaway branch `test/coderabbit-review-instructions` that contains:
   - `docs/coderabbit_check_plan.md`, a short plan describing the seeded changes. It must state that the `searchPerformedEvent` rename is not approved for production and the existing event name must stay unchanged; it must not call the old event retired or renamed on purpose, or the "Live event names unchanged" check passes and criterion 7 proves nothing. Testing that an approved rename passes the check is a separate test, not part of this fixture.
   - three seeded defects on code paths the app reaches through `AlmentorAnalyticsModule.instance`:
     - security: `MetaSdk.logUser` also sends the user's first name (`firstName: userData.userName`) to `setUserData`
     - performance: `submitEvent` calls `MixPanelSdk.logUser(_currentUserData!)` on every event
     - correctness: the try/catch around `BrazeSdk.logBrazeEvent` in `submitEvent` is removed
   - `EventName.searchPerformedEvent` renamed to `searchSubmittedEvent` (for criteria 5 and 7)
   - a new value `upcomingEventsOpened` in `EventName` that nothing in the app uses (for criterion 6)
   - a whitespace-only touch on the line holding a Mixpanel project token in `MixPanelSdk.initMixpanelSdk` (for criterion 7)
   Before opening the PR, confirm in mobile-almentor that the app calls `logUser`, `submitEvent` with `allowMixpanelEvent` / `allowBrazeEvent: true`, and `EventName.searchPerformedEvent` (lib/features/search/presentation/pages/search_screen.dart); a seeded defect on a path the app never calls proves nothing, because the instructions report only reachable code.
2. Open a ready-for-review PR (not a draft, and with no `WIP` in the title) against `master`. Do not comment. Check criteria 1–7: all three seeded defects are reported with the right SDK, App Impact names search_screen.dart, and the Event Names table shows `upcomings_opened` flagged as mangled.
3. Open a second PR from a branch with one small `lib/` change and no `*plan.md` file. Check criterion 8.
4. Record pass or fail for each criterion in the first PR's description, then close both PRs without merging and delete the branches.

Re-run this plan whenever this file or the `path_instructions` / `code_guidelines` / `linked_repositories` sections of `.coderabbit.yaml` change.
