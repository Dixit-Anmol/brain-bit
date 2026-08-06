# BrainBit Research Collector

Flutter app for raw EEG data collection from BrainBit 4-channel headsets using `neurosdk2`.

## What It Does

- Scans and connects to BrainBit, BrainBit Black, BrainBit2, BrainBit Pro, and BrainBit Flex families.
- Streams 4-channel EEG as `O1`, `O2`, `T3`, and `T4` with live visualization.
- Records host wall-clock timestamps, host monotonic timestamps, packet numbers, unwrapped packet indexes, device-relative elapsed time, markers, raw volts, and microvolts.
- Tracks packet gaps and cumulative loss from SDK packet counters, including wrap-around handling.
- Optionally records resistance/contact quality, MEMS motion, and FPG/PPG streams when the connected sensor exposes them.
- Requires an electrode impedance/contact-quality check before real-device streaming starts.
- Receives external marker events over UDP and keeps custom marker buttons locally.
- Exports each session as `manifest.json`, `eeg_raw.csv`, `quality.csv`, `mems.csv`, `fpg.csv`, and `events.csv`.
- Includes a web demo mode for reviewing the collection workflow and visualization in a browser.

## Exports And Markers

Desktop/mobile recordings default to `~/Documents/brainbit/<session_id>`.
Use **Change Export Folder** inside a session to select another destination.

The app listens for UDP markers on port `15333` while streaming. Plain text
markers and JSON payloads both work. A quick local sender is included:

```sh
python3 marker_test.py
```

Custom marker buttons added in the app are persisted locally and reappear on
later launches.

## Platform Notes

Real headset acquisition uses the native `neurosdk2` platform SDK, so use Android, iOS, macOS, or Windows for Bluetooth recording. Flutter web is available for demo/review and CSV download flow, but not for native BrainBit Bluetooth scanning.

## Run

```sh
flutter pub get
flutter run
```

For browser demo mode:

```sh
flutter run -d web-server --web-port 8080
```

## Verify

```sh
flutter analyze
flutter test
flutter build web
flutter build macos --debug
```
