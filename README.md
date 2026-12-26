# Floop Feedback SDK

Feedback capture for an existing Floop server project and version. The host app controls the feedback entry, selection highlight, disclosure and feedback form.

## Create a feedback credential

Use the Floop CLI with an authorized account and an existing server version:

```bash
floop login
floop feedback key --project demo --version-id ver_example
```

Creating a key rotates the old key for this version. The key permits submission only. Keep the Floop project owner's credentials in the owner's environment.

## Web

The package exports a client and a DOM selection utility. The host renders its own controls and form.

```javascript
import { createFeedbackClient, selectElement } from "@floop/feedback";

const floop = createFeedbackClient({
  serverUrl: "https://floop.example.com",
  projectId: "prj_example",
  versionId: "ver_example",
  feedbackKey: "flfb_example",
});

document.querySelector("#feedback-entry").addEventListener("click", () => {
  selectElement(selection => {
    // Replace openFeedbackForm with the host's UI.
    openFeedbackForm(async body => {
      const feedbackId = crypto.randomUUID();
      await floop.submitFeedback({ feedbackId, body, selection });
    });
  });
});
```

Keep the same feedbackId when retrying a submission. Optional image attachments are base64 encoded.

## Flutter

The Dart package exposes FloopFeedbackClient and a selection layer for elements registered by the host using GlobalKey. The host may pass a highlight color and implement its own feedback form using the selection callback. Add the package from `packages/flutter` as a path dependency during development.

## Download and resolve

```bash
floop comments --json-output --project demo --version-id ver_example
floop comments download --project demo --version-id ver_example --id sdk:UUID --attachment-id screenshot --output screenshot.png
floop comments resolve sdk:UUID --project demo --version-id ver_example
```

Use the exact `id` from the comment list. The owner sees prototype comments
(`type=comment`), manual SDK feedback (`type=feedback`) and exceptions
(`type=error`) together. Both SDKs send `anchor` for selections and `exception`
for errors alongside the legacy fields. The server assigns status and creation
time. The SDK credential only permits submission.

SDK feedback and its attachments are stored in the Floop version's S3 feedback prefix and are accessible through the owner API.

The Flutter example in `examples/flutter` shows how the host controls its floating button, selection mode, dialog and submission. Supply `FLOOP_SERVER_URL`, `FLOOP_PROJECT_ID`, `FLOOP_VERSION_ID`, and `FLOOP_FEEDBACK_KEY` as Dart defines when running the example. Platform scaffolding can be generated with `flutter create --platforms=web,android,ios .` inside the example directory before running it.

## QA error reports

Opt in per test session. Obtain consent and give the collector only a safe,
non-sensitive region. Screenshots are actual pixels, with no automatic masking.
Do not include real passenger details, login, payment or private messages.
Omit the boundary or canvas to send stack locations only. Normal SDK submission
does not install an error handler.

In Flutter wrap the approved widget in a RepaintBoundary keyed by safeCard.
Initialize in the same zone as the Flutter binding and dispose with the host.
Only one collector should own the global handlers at a time.

```dart
final errors = FloopErrors(client,
    allowed: () => qaConsent && isSafeScreen,
    safeBoundary: safeCard);
errors.install(); // FlutterError.onError and PlatformDispatcher.onError
try {
  await checkSeat();
} catch (error, stack) {
  await errors.record(error, stack);
  rethrow;
}
// In dispose:
errors.uninstall();
```

On the Web use a host-rendered safe canvas, such as a redacted diagnostic view.
There is no full-page DOM capture.

```js
import { installErrorCollection } from "@floop/feedback";
const errors = installErrorCollection(client, {
  allowed: () => qaConsent && isSafeScreen(),
  safeCanvas: () => document.querySelector("canvas[data-qa-safe]"),
});
// Listens for error and unhandledrejection. For handled errors use
// await errors.record(error). At the end of testing call errors.uninstall().
```

The version feedback endpoint accepts `exception` or legacy `context.floopError` with platform,
source, type and up to 24 file:line:column frames. The collectors omit raw
messages, URLs, absolute paths and local variables. Use non-sensitive source
filenames. Missing frames, minified code or a failed screenshot reduce the
evidence. Duplicate signatures are suppressed for 60 seconds with a five-signature
limit per collector per minute. This is best-effort reporting, not a native
crash dump, offline queue or guarantee of delivery on process termination.

Owner feedback list JSON includes diagnosis.location, fingerprint, suggestion
and method. Suggestions are rules based on the exception category. A fingerprint
groups a platform, exception type and first frame. Use the existing feedback
download command with attachment ID screenshot if present. Requires a server
with the SDK feedback routes enabled.
