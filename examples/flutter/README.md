# Floop Flutter demo

A fictional boarding pass demonstrates host-owned feedback controls. Change seat toggles 18A and 18C. Tap **Feedback** and tap the gate, seat, route, passenger, barcode or seat action, or drag a rectangle. Choose a category, describe the issue and submit. The conversation icon lists this session's reports.

Without configuration, **Save locally** keeps entries in memory only. Closing the app clears them. No network request is made in this mode.

## Run

From this directory, with Flutter stable installed:

```sh
flutter pub get
flutter test
flutter run -d chrome
```

For a native project, create the platform scaffolding once in a working copy:

```sh
flutter create --platforms=ios,android --org dev.floop .
flutter run -d <device-id> --dart-define-from-file=/path/outside/repo/demo.json
```

The optional JSON file takes FLOOP_SERVER_URL, FLOOP_PROJECT_ID, FLOOP_VERSION_ID and FLOOP_FEEDBACK_KEY. Use a version-scoped submission key from an SDK-enabled Floop server. Keep owner credentials out of the app. A compiled key is visible to users of the binary. The default development server is http://127.0.0.1:14900 on the iOS simulator. Use HTTPS on a physical phone.

The app supplies the trigger, highlight color, bottom sheet, category, retry behavior and receipt list. The SDK supplies widget hit testing, drag selection and HTTP submission. The submission includes the selected element, rectangle, viewport, page path, category and entered message. Manual feedback does not attach a screenshot. Choose **Test error** and confirm **Run test** to exercise opt-in timeout reporting with the fictional boarding pass as the capture boundary.
