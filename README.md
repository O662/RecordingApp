# Day Notes

Voice notes from the lock screen. Swipe a shortcut, talk, and the note is saved
with the time, turned into text **on the phone** (Whisper, no cloud), and filed
on that day's page.

## Install on your phone

1. On the phone: **Settings › About phone › Software information**, tap
   **Build number** 7 times, then turn on **Developer options › USB debugging**.
2. Plug the phone in and run:
   ```
   flutter run --release
   ```
   (or copy `build/app/outputs/flutter-apk/app-release.apk` to the phone and open it).
3. Open **Day Notes** once, allow the microphone, and tap **Download** on the
   banner to fetch the speech model (~148 MB, one time, Wi-Fi recommended).

## Start a note from the locked phone (Samsung One UI)

In the app, tap the **⚡** button for these options. Any of them works:

- **Quick Settings tile:** tap **Add tile** in that sheet (or swipe down twice ›
  ✎ › drag in **Quick Note**). Then on the lock screen, swipe down and tap
  **Quick Note**.
- **Lock screen shortcut:** long-press the lock screen (or **Settings ›
  Wallpaper and style** › tap the lock screen) › tap a bottom-corner shortcut ›
  choose **Quick Note** (red mic) from the apps list, *not* "Day Notes".
  Samsung's "actions" list is fixed by Samsung, so the app can't appear there.
- **Side button:** **Settings › Advanced features › Side button › Double
  press › Open app › Quick Note**.

Recording starts immediately. Tap **Save note**, or just press the **power button**, which
saves and goes back to the lock screen.

Your saved notes are never shown over the lock screen; tap **Unlock to see my
notes** (or open the app normally) to read them.

## Using the app

- Each day is its own page. Swipe right for earlier days, or use the arrows,
  **calendar** (jump to a date), **list** (every day that has notes) and
  **search** (all transcripts).
- Tap a note to fix the text. **⋮** has copy, transcribe again and delete.
  ▶ plays the original recording.
- Recordings made before the model is downloaded are transcribed
  automatically once it is.

## How it's built

| Piece | Where |
|---|---|
| Lock screen launcher (`Quick Note`) | `android/.../QuickRecordActivity.kt` + manifest |
| Show-over-lock-screen, unlock prompt, keep screen on | `android/.../MainActivity.kt` ↔ `lib/services/launch_channel.dart` |
| Recording (16 kHz mono WAV) | `lib/screens/record_screen.dart` (`record` package) |
| On-device transcription | `lib/services/transcriber.dart` (`whisper_ggml`, model `base.en`) |
| Storage (SQLite + WAV files) | `lib/data/notes_repository.dart` |
| Day pages / search / day list | `lib/screens/` |

Smaller APK for a single phone: `flutter build apk --release --split-per-abi`
and install the `arm64-v8a` one.
