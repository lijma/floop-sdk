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
floop feedback list --project demo --version-id ver_example
floop feedback download --project demo --version-id ver_example --feedback-id UUID --attachment-id screenshot --output screenshot.png
floop feedback resolve UUID --project demo --version-id ver_example
```

Feedback and its attachments are stored in the Floop version's S3 feedback prefix and are accessible through the owner API.

The Flutter example in `examples/flutter` shows how the host controls its floating button, selection mode, dialog and submission. Supply `FLOOP_SERVER_URL`, `FLOOP_PROJECT_ID`, `FLOOP_VERSION_ID`, and `FLOOP_FEEDBACK_KEY` as Dart defines when running the example. Platform scaffolding can be generated with `flutter create --platforms=web,android,ios .` inside the example directory before running it.
