# Specialized Miuix control pass (2026-12-28)

## Source baseline

Read the pinned upstream checkout at `output/playwright/miuix-m0-20261227/upstream`
(commit `11f6898ce364ff38a8b5f4bfb0e0c3a66094aa06`): `Button.kt`
(16dp rounding, 40dp minimum with internal padding), `TextField.kt`
(16dp rounding, semantic secondary-container fill and primary focus),
`SmallTitle.kt`, `Card.kt`, and preference/overlay components. Continue the
existing independent Flutter implementation and 48dp accessible interaction
targets; no Compose code or new dependencies.

## Scope

- AI conversation: neutral shared-shape quick command buttons, shared input
  shape/focus behavior, empty-send disabled and 48dp tool-call targets.
  Long tool-call names wrap and the existing detail sheet retains the duration.
- AI configuration: shared grouped switch, the controlled centered-wheel or
  searchable provider binding with correct text/vision model description and
  confirm-before-write, responsive connection test buttons and destructive
  action styling. Provider endpoints and API keys remain unchanged.
- Online lessons: grouped audio/event rows, selected audio emphasis, responsive
  numeric settings/actions at large text, tag management scrolls in keyboard-
  constrained sheets. Existing playback/schedule/account checks stay intact.
- Report: the external close/next, download and share action controls use
  shared theme and touch sizing. Reserve sufficient bottom scroll space for
  the action group at larger fonts. Paper story visual and export artwork
  (372 logical pixels wide) remain independent designs; no change to artwork
  export, report aggregation, or original sharing behavior. The existing
  share callback is not a verified OS share operation.

## Evidence

Final Windows focused widget/provider verification: 79/79 passed (nine test
files), nine targeted files analyzed with no issues, diff check clean.
Twenty new matrix cases exercised 390dp/1x and 320dp/2x, both themes, including
actual AI fallback send, provider wheel confirmation and validation, lesson
playback/stop and tag creation/system return, report navigation and full fixed
export-artwork dimensions. The tag sheet controller now remains alive until
its actual modal route completes its exit animation.

34 real-widget screenshots in output/qa-runtime/miuix-specialized-20261228/,
with final-tests.log. Reviewed ordinary and accessibility-size examples.
No physical device, live AI request, APK install or publication performed.

The integrated quick run exposed a font-independent scroll locator issue:
the tag manager action was constructed but just off-screen with the default
widget-test font. The real scroll gesture now brings the stable action into
the hit-testable viewport before opening the sheet and creating a tag.
Online lessons + home shell passed 25/25 without font environment variables
and 25/25 with the Noto/Material screenshot environment. Logs:
no-font-env-final.log and real-font-env-final.log in the same folder.
