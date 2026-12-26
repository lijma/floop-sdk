# Floop SDK

[![SDK tests](https://github.com/lijma/floop-sdk/actions/workflows/ci.yml/badge.svg)](https://github.com/lijma/floop-sdk/actions/workflows/ci.yml)
[![GitHub release](https://img.shields.io/github/v/release/lijma/floop-sdk)](https://github.com/lijma/floop-sdk/releases)
[![MIT license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Collect user feedback and exception reports inside your Web or Flutter app.** Users can point to the exact button, widget or region they mean. When a test session goes wrong, Floop can also record the exception type, stack locations and an optional screenshot. Both reports belong to the version your team is testing.

Your app controls the entry point, highlight, feedback form and consent flow. Use a floating button, a help menu or an existing support screen.

[Try the demo](#try-the-demo) · [Web](#web) · [Flutter](#flutter) · [Error reports](#error-reports) · [Review with the CLI](#review-with-the-cli)

| A traveler suggests a change | A seat request times out |
| --- | --- |
| <img src="docs/images/widget.png" width="236" alt="The traveler selects Gate B12 and suggests highlighting it when boarding starts"> | <img src="docs/images/timeout.png" width="270" alt="The error attachment contains the fictional boarding pass and timeout notice"> |
| The app sends the message, selected widget and its bounds. | The app sends a `TimeoutException` with stack locations. Only the approved card area appears in the attachment. |

## Try the demo

With Flutter stable and Chrome installed, run the [boarding pass example](examples/flutter/) without a Floop account.

```sh
git clone --branch v0.2.0 https://github.com/lijma/floop-sdk.git
cd floop-sdk/examples/flutter
flutter pub get
flutter run -d chrome
```

Tap **Feedback**, select **Gate B12** or drag a rectangle, write a suggestion and choose **Save locally**. Open the conversation icon to see the report. Try **Test error** → **Run test** to simulate a timeout. Without a configured server, reports stay in memory until you close the demo.

For the [Web example](examples/web/index.html), run `python3 -m http.server 8080 --bind 127.0.0.1` from the repository root. Open [the local demo](http://127.0.0.1:8080/examples/web/), enter the settings below and choose **Give feedback** → **Select element** → **Continue**.

## Connect a project

For an HTML build or live website, start with a [browser review](https://github.com/lijma/floop-server-doc#start-a-browser-review). No SDK is needed for that workflow. For in-app reports, [publish a version](https://github.com/lijma/floop-client#publish-a-version) and use the returned `serverProject` and `versionId` as your SDK project and version IDs.

Use [Floop SaaS](https://floop-server.vercel.app) or a compatible Floop server with SDK feedback enabled. Choose a ready version for the build you are testing. You will need its project ID (`prj_…`), version ID (`ver_…`) and a submission key.

From a [workspace already linked to your project](https://github.com/lijma/floop-client#quickstart), use [Floop CLI](https://github.com/lijma/floop-client) 2.2.0 or later. Replace `demo` with the local project name and `ver_example` with its server version ID.

```sh
python -m pip install "floop>=2.2.0"
floop login
floop feedback key --project demo --version-id ver_example
```

**Issuing a key replaces the previous key for this version.** Reuse the current key if one already exists. The SDK key permits submissions only. Anyone with access to a browser bundle or an app binary may recover it. Keep owner tokens and CLI credentials out of your app.

## Web

Install the ES module from [GitHub Releases](https://github.com/lijma/floop-sdk/releases/tag/v0.2.0) with Node.js 20+ and npm.

```sh
npm install https://github.com/lijma/floop-sdk/releases/download/v0.2.0/floop-feedback-0.2.0.tgz
```

Add `<button id="feedback" type="button">Give feedback</button>` to your page. Run this module after the button mounts. Replace the three placeholders with your version settings.

```js
import { createFeedbackClient, selectElement } from "@floop/feedback";

const client = createFeedbackClient({
  serverUrl: "https://floop-server.vercel.app",
  projectId: "prj_example",
  versionId: "ver_example",
  feedbackKey: "YOUR_SUBMISSION_KEY",
});

document.querySelector("#feedback").addEventListener("click", () => {
  selectElement(async (anchor) => {
    const body = window.prompt("What should change here?")?.trim();
    if (!body) return;
    try {
      const { feedbackId } = await client.submitFeedback({ body, anchor });
      console.log("Feedback received", feedbackId);
    } catch {
      window.alert("Could not send feedback. Please try again.");
    }
  });
});
```

The next click picks an element. Escape cancels. Use `selectRegion` for a drag rectangle, or send `{ body }` for general feedback. The [full example](examples/web/index.html) replaces the prompt with a dialog and draws the hover outline. [TypeScript definitions](packages/web/src/index.d.ts) ship with the package.

## Flutter

Pin the SDK subdirectory in your app’s `pubspec.yaml`, then run `flutter pub get`.

```yaml
dependencies:
  floop_feedback:
    git:
      url: https://github.com/lijma/floop-sdk.git
      ref: v0.2.0
      path: packages/flutter
```

Import the package in your Dart file. This function accepts text from your form and an optional selection. It returns the server receipt so the app can confirm delivery.

```dart
import 'package:floop_feedback/floop_feedback.dart';

final client = FloopFeedbackClient(
  serverUrl: Uri.parse('https://floop-server.vercel.app'),
  projectId: 'prj_example',
  versionId: 'ver_example',
  feedbackKey: const String.fromEnvironment('FLOOP_FEEDBACK_KEY'),
);

Future<String> sendFeedback(String text, [FloopSelection? selection]) {
  return client.submit(body: text, selection: selection);
}
```

Pass the key at build time as shown in the [Flutter demo setup](examples/flutter/README.md). Catch submission failures in the form, keep the draft and call `client.close()` when the client is no longer needed.

To let users point at a widget, register a `GlobalKey` on each target. While picking, wrap the content in `FloopSelectionLayer`. Pass the keys in `targetKeys`. In `onSelected`, close selection mode, open your form and pass the selection to `sendFeedback`. Users can also drag over an unregistered area. See the [complete widget implementation](examples/flutter/lib/main.dart).

## Error reports

Error collection is **off by default**. Enable it for consenting testers on safe screens. Both examples below start with reporting disabled. Set the flag from your consent and screen state, and clear it before navigating to sensitive content.

### Browser errors and unhandled rejections

```js
import { installErrorCollection } from "@floop/feedback";

let canReport = false;
const errors = installErrorCollection(client, {
  allowed: () => canReport,
  // Optional. Supply only a canvas drawn specifically for diagnostics.
  // safeCanvas: () => document.querySelector("canvas[data-qa-safe]"),
});

// Inside a catch block, use await errors.record(error).
// When the session ends, call errors.uninstall().
```

### Flutter framework and asynchronous errors

```dart
bool canReport = false;
final errors = FloopErrors(client, allowed: () => canReport);

void startSession() => errors.install();
void endSession() => errors.uninstall();
```

Install one collector after Flutter initialization in the same zone as the binding. For a handled exception, use `await errors.record(error, stack)` inside `catch (error, stack)`. To include a screenshot, wrap only an approved subtree in `RepaintBoundary` and pass its `GlobalKey` as `safeBoundary` to `FloopErrors`.

### What gets sent

| Report | Evidence | What to check before enabling |
| --- | --- | --- |
| User feedback | Message, optional selection, context and image attachments | Web selections include the origin and path, CSS selector, bounds and viewport. Flutter uses the target name, bounds, viewport and optional page. Paths and IDs can identify users. |
| Automatic exception | Platform, source, exception category and up to 24 matching `file:line:column` locations | Collectors omit raw messages and local variables. Filenames can still contain sensitive information. Minified builds may have few useful frames. |
| Optional screenshot | Pixels from the specified Web canvas or Flutter boundary | **No automatic masking.** Leave capture unconfigured for login, payment or private content. A failed capture can still yield a stack-only report. |

Each collector suppresses duplicate signatures for 60 seconds and accepts up to five distinct signatures in that window. Delivery is best effort. Concurrent reports may be dropped. There is no offline queue or native process crash dump. For manual retries, create a UUID once and reuse it as `feedbackId` for that report.

## Review with the CLI

The project owner can read prototype comments (`comment`), in-app feedback (`feedback`) and exceptions (`error`) together. No source flag is required.

```sh
floop comments --project demo --version-id ver_example --json-output
```

Check `warnings` before assuming the list is complete. Read `anchor` for a selection or `exception.frames` for stack locations. Group similar errors by `diagnosis.fingerprint`. The server’s suggestion uses rules. Check the source code for the affected build before deciding on a fix.

Copy the exact `id` from the response, including the `sdk:` prefix. Download a screenshot only when `attachments` lists an item named `screenshot`. Resolve the report after verifying the fix.

```sh
floop comments download --project demo --version-id ver_example --id sdk:UUID --attachment-id screenshot --output screenshot.png
floop comments resolve sdk:UUID --project demo --version-id ver_example
```

To investigate with Codex or Claude Code, [install the CLI skill](https://github.com/lijma/floop-client#use-with-a-coding-agent). Match stack locations to the affected source revision before acting on a suggestion. [See how the pieces fit together](https://github.com/lijma/floop-server-doc#how-it-works).

## Contributing

Run the checks for the package you change from the repository root.

```sh
(cd packages/web && npm test)
(cd packages/flutter && flutter pub get && flutter analyze && flutter test --coverage)
```

[Open an issue](https://github.com/lijma/floop-sdk/issues) with your SDK version, platform and a minimal reproduction. Use fictional data and remove keys, user screenshots and private stack traces. Pull requests should include a regression test for behavior changes.

## License

[MIT](LICENSE) © 2026 floop
