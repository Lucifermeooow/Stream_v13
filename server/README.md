# OAuth / Multistream server

The APK can open these routes:

- GET /auth/youtube/start
- GET /auth/facebook/start
- GET /auth/tiktok/start

The server must implement the real OAuth flow for each provider and keep client secrets on the server.

Do NOT put YouTube/Facebook/TikTok client secrets in the APK or GitHub repository.

After OAuth, the server can store the provider access/refresh tokens and use the provider APIs according to their current permissions and live-streaming requirements.

The APK currently publishes one RTMP stream to the configured Red5/multistream ingest URL.
