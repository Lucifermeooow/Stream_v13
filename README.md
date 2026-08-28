# Stream v13 v12

Clean Flutter Android RTMP broadcaster.

## What this version fixes

- Uses `rtmp_streaming: 1.0.8`.
- Uses `stopStreaming()` instead of the 2.0.x API mismatch.
- Uses `switchCamera` compatible with the 1.0.8 API.
- Does not attempt to install Android SDK 37.
- Builds against Android SDK 36.
- GitHub Actions uploads `app-release.apk`.
- Includes YouTube / Facebook / TikTok OAuth buttons as backend entry points.
- RTMP stream is sent from the phone to the configured Red5/multistream server.

## GitHub

Upload the contents of this folder to the repository root.

The workflow is:

`.github/workflows/build-apk.yml`

After pushing to `main`:

GitHub → Actions → Build Stream v13 APK

Then download:

`stream-v13-apk`

## Important

The provider OAuth client secrets must stay on the server.

The APK does not contain fake or invented platform stream keys.

The RTMP URL field contains the Red5 ingest URL.

The server is responsible for forwarding the incoming stream to the selected destinations.
