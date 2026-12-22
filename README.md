# MXW01 Studio

![Flutter application](https://img.shields.io/badge/Flutter-app-02569B?logo=flutter)
![Supported platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Android-0078D4)
![Dart SDK](https://img.shields.io/badge/Dart-SDK%20%5E3.11.3-0175C2?logo=dart)
![CI](https://github.com/David-dev-web/mxw01-studio/actions/workflows/ci.yml/badge.svg)

MXW01 Studio is a Flutter application for discovering, connecting to, and printing images on the **Satzuma MXW01 Bluetooth LE thermal printer**. It provides a responsive dashboard and a print studio for preparing monochrome images at the printer's fixed 384-pixel width.

The app uses Material 3, system dynamic colors where available, and a floating glass-style navigation control. The current interface text is primarily German; this project documentation is in English.

## Supported platforms

| Platform | Status | Notes |
| --- | --- | --- |
| Windows desktop | Implemented | Uses Flutter's Windows desktop runner and Windows BLE support from `universal_ble`. |
| Android | Implemented | BLE scan/connect permissions are declared in the Android manifest. A BLE-capable device is required. |
| iOS, macOS, Linux, Web | Not currently supported by this project | No corresponding application targets are present in the repository. |

## Screenshots

No screenshots are currently checked in. Replace the placeholders below with captures from your own Windows or Android device when available.

<!-- Suggested assets: docs/screenshots/overview.png, studio.png, and printer-connected.png -->

| Overview and printer status | Studio editor |
| --- | --- |
| **Screenshot placeholder**
  Capture the dashboard with the printer status and quick actions. | **Screenshot placeholder**
  Capture the image preview and adjustment controls. |

| Device search and connection |  |
| --- | --- |
| **Screenshot placeholder**
  Capture the discovered MXW01 device and connection state. |  |

## Features

### Implemented

- Four views: **Overview**, **Studio**, **Devices**, and **Settings**.
- Responsive dashboard layouts with a floating, draggable bottom navigation and spring snapping.
- Material 3 light and dark themes, system theme mode, and dynamic color schemes when the platform supplies them.
- BLE device discovery for names containing `MXW`, including scan progress, a device list, and RSSI display.
- Connection state, printer status, print progress, and user-visible error messages.
- Optional automatic reconnect to the last successfully connected printer after app start or an unexpected link loss.
- A bounded in-memory print queue that serializes prepared jobs and keeps completed or failed jobs visible until cleared.
- A dismissible first-use guide for powering the printer, connecting it, and starting a test print.
- Paper feed and a small built-in **384 × 64** black-and-white test pattern.
- Image import through the platform file picker for PNG, JPG/JPEG, BMP, and GIF files.
- Print preview and image adjustments for brightness, contrast, threshold, inversion, rotation, and scale/crop, with numeric values and reset.
- Threshold, Floyd-Steinberg, Atkinson, and ordered dithering, plus presets for standard output, sharp text, photos, high contrast, and barcodes.
- Compact print studio with a reduced-height preview, tighter card spacing, and side-by-side import/print actions when the available width allows it.
- Dithering is grouped under expandable advanced image options; brightness, contrast, and threshold remain directly available.
- Slider values and print progress expose labels to screen readers, and primary actions retain touch targets of at least 48 logical pixels.
- Image processing is debounced during slider movement and runs away from the UI isolate. The preview is isolated from nearby widget repaints.
- The floating navigation remains anchored above the system safe area; studio scrolling reserves extra space below its final controls.
- Image printing through the existing MXW01 print service. A ready-state guard prevents overlapping jobs through the app's printer provider.
- A touch- and mouse-operated text canvas for multiline text, size, weight, alignment, and simple symbols.
- QR creation for URLs, free text, and Wi-Fi network credentials. QR images use a white quiet zone and threshold-only monochrome output.
- Built-in print templates, user-saved local templates, and local print history with reprint and favorite actions.
- A template gallery with **My Templates**, **Discover**, and **Print History** sections, category filters, search, previews, favorites, and local saving.
- Discover currently uses bundled offline examples. Its repository accepts a future catalog source through an interface; no third-party template API or online license has been selected.
- Catalog metadata is validated against a fixed, non-executable schema. Raster imports are limited to PNG/JPEG, size-capped, decoded with pixel limits, and converted through the shared 384-pixel image processor.
- Appearance and print preferences persist locally, including theme, reduced motion, compact layout, glass opacity, and default image settings.
- Android adaptive launcher and monochrome icons use additional transparent safe-area padding. Android splash art is configured separately; the original source artwork and Windows icon remain unchanged.
- Bounded BLE connection, GATT, and write operations; link loss resets the print state without waiting for a full response timeout.
- Image, QR, and text-editor input limits that avoid excessive memory use on mobile devices.

### Manually verified on hardware

The project maintainer has reported successful use with a physical MXW01 printer, including BLE connection, paper feed, and image printing. This is manual device validation, not a claim that every automated test currently passes on every platform or printer revision.

### Automated test coverage present in the repository

The repository contains tests for image processing, QR payload formatting, navigation, local persistence, the template-panel regression, catalog fallback and metadata validation, 384-pixel raster preparation, and a narrow studio viewport with larger text. See [Tests and quality checks](#tests-and-quality-checks) for commands.

## Requirements

- Flutter SDK with a Dart SDK satisfying the constraint in `pubspec.yaml` (`^3.11.3`).
- Git and network access for retrieving Flutter packages.
- **Windows:** Windows 10/11, Flutter's Windows desktop support, and Visual Studio with the **Desktop development with C++** workload.
- **Android:** Android Studio/Android SDK and an Android device or emulator. BLE printing requires a physical BLE-capable Android device and an MXW01 printer; an emulator cannot provide the printer hardware.
- The printer should be powered on and not actively connected to another phone or application.

Check your local toolchain before building:

```bash
flutter --version
flutter doctor -v
flutter devices
```

## Installation

From the project root:

```bash
flutter pub get
```

If Flutter reports a missing Windows desktop target, enable it once for your Flutter installation:

```bash
flutter config --enable-windows-desktop
```

Official setup guides: [Flutter on Windows](https://docs.flutter.dev/platform-integration/windows/setup) and [Flutter on Android](https://docs.flutter.dev/platform-integration/android/setup).

## Run and build

### Windows

```powershell
flutter doctor -v
flutter devices
flutter run -d windows
```

Build a Windows desktop release with:

```powershell
flutter build windows
```

### Android

Enable Developer options and USB debugging on a physical device, connect it, then run:

```powershell
flutter doctor -v
flutter devices
flutter run -d <android-device-id>
```

Build a release APK with:

```powershell
flutter build apk --release
```

The Android manifest declares BLE scan/connect permissions for Android 12+ and legacy Bluetooth/location permissions for older Android versions.

For distribution, create a private upload key and add the following untracked
`android/key.properties` file. `*.jks`, `*.keystore`, and `key.properties` are
ignored by Git.

```properties
storeFile=upload-keystore.jks
storePassword=replace-with-your-store-password
keyAlias=upload
keyPassword=replace-with-your-key-password
```

With this file present, release builds use the private key. Without it, the
Gradle script deliberately uses the Android debug key only so local release
verification remains possible; do not distribute that APK. For Play Store
delivery, prefer:

```powershell
flutter build appbundle --release
```

## Using the app

1. Open **Devices** (or the device-search panel on **Overview**) and select **Search**.
2. Choose the discovered MXW01 and connect. The app discovers the printer's GATT services and shows its connection state.
3. In **Studio**, import an image or use the built-in test pattern preview. Adjust the monochrome output as needed.
4. Connect the printer before printing. The app shows job progress and the resulting success or error message.
5. From **Overview**, **Paper feed** advances 40 lines; **Test print** asks for confirmation before printing a small 384 × 64 pattern.

Image editing and preview preparation do not require an active printer connection.

### Studio layout and accessibility

The Studio adapts its content to the available window width on Android and Windows. On narrow screens, compact headers and cards reduce scrolling while preserving large action targets. Import and print actions share a row when there is enough room; otherwise they stack. Dithering is available in the expandable **Advanced image options** section.

Brightness, contrast, and threshold sliders report their current numeric values to assistive technologies. Print progress and status are announced with text as well as visual indicators. The floating navigation preserves its draggable spring snapping, respects the system safe area, and honors reduced-motion settings. The Studio scroll area includes bottom clearance for the floating navigation.

Image adjustments schedule processing after a short pause in slider input. Conversion and preview encoding run in a background isolate, and stale results are discarded when a newer adjustment is underway.

## Key implementation files

| File | Responsibility |
| --- | --- |
| `lib/core/utils/image_processor.dart` | Shared preview and print conversion, resizing, rotation, thresholding, dithering, and bit packing. |
| `lib/ui/screens/studio/studio_editor.dart` | Compact image studio, controls, preview, tool switching, and print submission. |
| `lib/ui/screens/studio/studio_library_panel.dart` | Local templates, Discover gallery, search, categories, favorites, and history. |
| `lib/services/template_gallery_repository.dart` | Replaceable catalog source, offline sample fallback, schema validation, and raster preparation. |
| `lib/ui/screens/studio/template_artwork_renderer.dart` | Safe app-owned template previews and 384-pixel artwork rendering. |
| `lib/services/local_studio_store.dart` | Local print history, saved-template files, and favorite IDs. |
| `lib/providers/app_preferences_provider.dart` | Locally persisted theme and print preferences. |
| `lib/ui/widgets/floating_glass_navigation.dart` | Safe-area floating navigation, drag tracking, and spring snapping. |

## Architecture and project structure

The application uses Riverpod providers for navigation, persisted preferences, local studio data, BLE scan state, and printer state. BLE scanning and printer protocol work are kept in separate services; image conversion is isolated in a utility.

```text
lib/
├── main.dart
├── core/
│   ├── constants/ble_constants.dart   # GATT UUIDs and printer limits
│   ├── models/models.dart              # Device and application states
│   └── utils/
│       ├── command_builder.dart        # MXW01 packets and response parsing
│       ├── crc8.dart                   # CRC-8 helper
│       └── image_processor.dart        # Resize, monochrome output, preview
├── providers/
│   ├── app_navigation_provider.dart
│   ├── app_preferences_provider.dart
│   ├── ble_provider.dart
│   └── printer_provider.dart
├── services/
│   ├── ble_service.dart                # Discovery and scan lifecycle
│   └── printer_service.dart            # GATT setup, writes, print jobs
└── ui/
    ├── screens/dashboard/              # Overview, devices, settings
    ├── screens/studio/                 # Image import and print editor
    ├── theme/app_theme.dart
    └── widgets/                        # Floating navigation and glass UI

test/
├── floating_glass_navigation_test.dart
├── image_processor_test.dart
└── widget_test.dart

android/                                # Android app and BLE permissions
windows/                                # Flutter Windows desktop runner
```

### Declared packages

| Package | Purpose in the current app |
| --- | --- |
| `flutter_riverpod` | Provider-based state and dependency access. |
| `universal_ble` | Cross-platform BLE scanning, GATT discovery, notifications, and writes. |
| `image` | Decode, resize, and encode images for preview and printing. |
| `qr_flutter` | Generate QR matrices for preview and export. |
| `shared_preferences` | Persist lightweight appearance and print preferences. |
| `path_provider` | Store local templates and history in the application support directory. |
| `file_selector` | Open the platform file picker for image import. |
| `dynamic_color` | Use platform-provided Material color schemes where available. |
| `flutter_test`, `flutter_lints` | Widget/unit test framework and lint rules. |

`cupertino_icons`, `riverpod_annotation`, and `go_router` are also declared in `pubspec.yaml`, but no direct imports or use were found in the current `lib/` sources. Review these dependencies before relying on them or removing them.

## Bluetooth communication

The BLE services are based on the MXW01 reference implementation and the characteristics declared by the printer. The app does not hard-code a GATT service UUID: after connecting it discovers services and uses the service containing each required characteristic.

| Role | Characteristic UUID |
| --- | --- |
| Control writes | `0000ae01-0000-1000-8000-00805f9b34fb` |
| Printer responses and notifications | `0000ae02-0000-1000-8000-00805f9b34fb` |
| Image/feed data writes | `0000ae03-0000-1000-8000-00805f9b34fb` |

At a high level, the current flow is:

1. Scan for devices whose names contain `MXW` (the scan window is 10 seconds).
2. Connect and discover the printer's GATT services and characteristics.
3. Subscribe to notifications on AE02. Responses are parsed and matched to the command awaiting a response.
4. Send control packets on AE01 and monochrome image/feed bytes on AE03. The write mode is selected from the discovered characteristic properties; image data is sent in chunks of at most 20 bytes.
5. Wait for printer acknowledgements and the print-complete notification. Link loss and operation failures are exposed through printer state and the UI.

The print path uses the existing packet builder and CRC helper. Its control sequence and packet formats are protocol-specific; do not change them without checking the reference implementation and validating on physical hardware.

## Image processing and print width

The MXW01 print head is treated as **384 pixels wide**, or **48 bytes per row** at one bit per pixel. Imported images are resized proportionally to 384 pixels; the resulting height depends on the source aspect ratio.

The processor composites transparent pixels onto white, calculates grayscale luminance, applies brightness and contrast, then uses threshold, Floyd-Steinberg, Atkinson, or ordered dithering. Rotation and zoom/crop controls run before conversion. Preview and print bytes use the same per-pixel black/white decisions. Black pixels are packed least-significant-bit first within each byte, matching the Python reference. Each row is 48 bytes.

The initial Studio preview is the built-in 384 × 64 test pattern. Supported import extensions in the current UI are `.png`, `.jpg`, `.jpeg`, `.bmp`, and `.gif`.

QR export is rendered on a white 384 × 384 canvas with a 32-pixel quiet margin. QR images are printed without dithering to protect module edges. Wi-Fi payloads escape reserved characters and support open and hidden networks.

Local templates and print history are stored under the platform application-support directory. History is capped at 50 entries and 20 MB of packed print data; user templates are capped at 40. Only prepared printer data and print settings are recorded, not a copy of the imported source image.

## Tests and quality checks

Format the changed Dart files, then run the analyzer and all tests from the project root:

```bash
dart format lib test
flutter analyze
flutter test
```

GitHub Actions runs `flutter analyze` and `flutter test` for every push and
pull request through [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

Run a focused test file with:

```bash
flutter test test/image_processor_test.dart
flutter test test/floating_glass_navigation_test.dart
flutter test test/qr_code_test.dart
flutter test test/local_studio_store_test.dart
flutter test test/template_gallery_test.dart
flutter test test/studio_editor_test.dart
```

The current test files cover:

- Image width/height scaling, threshold behavior, preview/packed-pixel agreement, brightness/contrast, all dithering modes, and synchronous/background processing parity.
- Navigation taps, drag position, nearest-tab snapping, end-bound clamping, and reduced-motion behavior.
- QR payload escaping and text/QR editor rendering at a narrow viewport with larger system text.
- Local print-history and template persistence, favorites, and removal.
- Opening the template section, catalog source fallback, executable-field rejection, and raster conversion to 384-pixel printer data.
- Application smoke rendering.

These tests do not replace testing with a real printer. Run the commands above against the checkout and toolchain you are using.

## Known limitations

- Printing is for the fixed 384-pixel MXW01 width; arbitrary printer widths are not configurable.
- The print queue is intentionally limited to three active jobs and does not provide cancellation because the MXW01 protocol has no verified cancel command.
- The Discover screen currently shows bundled offline samples. A remote source can be injected behind `TemplateCatalogSource`, but no external API is configured or endorsed.
- Image import uses the platform file picker. The app does not implement a separate in-app gallery browser.
- Only the listed raster extensions are offered by the import picker; SVG/PDF and document layout are not implemented.
- A BLE emulator cannot validate printer discovery, connection, acknowledgements, or physical output.
- Without a private `android/key.properties`, local release verification uses
  the Android debug key. Configure the private upload key described above
  before publishing an APK or App Bundle.
- There is no automated hardware test rig; validate BLE discovery and physical
  printing with a real MXW01 before distribution.

## Roadmap (planned, not implemented)

Possible future work, subject to project priorities:

- Add reusable QR and label layout templates with more configurable print dimensions.
- Add QR decoding assertions to automated tests when a lightweight cross-platform decoder is available.
- Review unused declared dependencies and remove them if they are not needed.

## Credits and licensing notes

The MXW01 protocol and image-printing behavior were developed with reference to **[MXW01 Thermal Printer Tool](https://github.com/PinThePenguinOne/MXW01_Thermal-Printer-Tool)** by PinThePenguinOne. That Python project documents image preparation, Bluetooth communication, paper feed, and test printing; it is the primary reference used by this project.

As checked, neither this project root nor the Python reference repository's visible root contains a `LICENSE` file, and the reference README does not state a license. This README preserves attribution but does not assert a reuse license. Confirm the applicable terms with the respective project owner before redistributing copied or derived source code.

MXW01 Studio is an independent companion application and is not presented as an official Satzuma product.
