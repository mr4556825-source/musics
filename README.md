# SYNCWAVE

Status: not yet compiled or tested.

## Build (free, on GitHub)
1. Create a repository and upload these files, including the `.github` folder.
2. Open Actions, run `build`, and download `syncwave-apk` and `syncwave-windows`.

Local build: install Flutter, run `bash tool/setup.sh`, then `flutter build apk` or `flutter build windows` (needs Visual Studio C++ tools).

## Install and pair
- Windows: unzip, run `syncwave.exe` (keep the DLLs beside it). Allow it on private networks in the firewall prompt.
- Android 11+: install the APK, allow audio access, choose a folder inside `Music`.
- Choose a folder on both. Tap the link icon on the phone and enter the PC's code.

## Limits
- Sync runs while both apps are active; Android may suspend it in the background. No background playback service.
- The phone drives sync (both directions); the PC listens on TCP 47800.
- Requests are authenticated, but file contents are not encrypted. Use trusted Wi-Fi.
- Deletions are not synced, so a file deleted on one side returns from the other.

## Manual tests
1-2. Play a song on each device. 3. Pair. 4-5. Add a song on each side and wait 30 s.
6. Confirm no duplicates. 7. Turn Wi-Fi off mid-transfer; no partial song should appear.
8. Turn Wi-Fi on; sync should resume.

## Dependencies (verify licenses on pub.dev)
Flutter, path, crypto, path_provider: BSD-3. just_audio: MIT/Apache-2.0. just_audio_windows, file_picker, nsd, permission_handler: MIT. sqflite, sqflite_common_ffi: BSD-2.
