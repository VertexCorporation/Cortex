# Cloud Sync Architecture (Data & Sync)

Opt-in hybrid storage: SQLite on the device stays the source of truth for the UI; an account's chats can additionally be mirrored to Firestore (+ media in Cloud Storage) and pulled onto other devices. Cost analysis and alternatives: `docs/sync/maliyet-analizi.md`. Project setup (rules, TTL, Fulcrum callable): `docs/sync/setup.md`.

## Files (`lib/sync/`)

| File | Responsibility |
|---|---|
| `schema.dart` | `SyncSchema` — v14 tables, change-capture triggers, `message_meta` ordering, v13→v14 migration statements |
| `codec.dart` | `SyncCodec`, `SyncMediaRef` — row ⇄ document mapping, canonical payload hash (pure Dart) |
| `engine.dart` | `SyncEngine` — push (outbox), delta pull, conflict rules, deferral of the open chat, media upload/download, scoped deletes |
| `remote.dart` | `SyncRemote` interface, `FirestoreSyncRemote` (Firestore + Storage + `syncDeleteCloudData` callable) |
| `controller.dart` | `SyncController` (Provider) — binds the per-account DB on auth changes, decides when to sync, settings toggles |
| `preferences.dart` | `SyncPreferences`, `SyncCursor` — per-uid settings, cursors, wipe epoch, device id |
| `open_conversation.dart` | `OpenConversationTracker` — chat currently on screen (set by `ConversationProvider`) |
| `storage_usage.dart` | `StorageUsageService` — per-category device usage, cache clear (keeps files any account's chats reference), downloaded models, generated documents and synced media |
| `export.dart` | `ChatExportService` — zip with `chats.json` + media |

UI: `settings/sections/data_sync.dart` (entry row), `settings/data_sync/screen.dart`, `storage_bar.dart`, `downloads.dart`.

## Local database

- **Per-account files.** `DbHelper.bindAccount(uid)` switches to `chat_<uid>.sqlite`; the legacy shared `chat.sqlite` is adopted once by the first account that opens the app (existing users keep their history). Web keeps the shared file (IndexedDB cannot be renamed).
- **v14 tables:** `sync_control` (capture on/off + `applying` flag), `sync_outbox` (coalesced durable queue, PK kind+id), `sync_state` (last hash/bytes/tombstone agreed with the server), `sync_inbox` (remote changes parked for the open chat), `media_blobs`, `remote_media`, `message_meta` (uuid → `createdAt`).
- **Change capture by triggers** on `conversations`/`messages`, active only when `sync_control.enabled = 1 AND applying = 0`. No write path in `ChatStorageService` had to change, and the engine never echoes its own remote writes.
- **Ordering.** `message_meta.createdAt` survives `saveCurrentMessages`' delete + re-insert and is monotonic within a chat per device. After applying remote messages the chat is renumbered by `(createdAt, uuid)`.

## Remote layout

```
users/{uid}/syncConversations/{conversationId}
users/{uid}/syncMessages/{messageUuid}        (conversationId field)
users/{uid}/syncState/state                    { wipeEpoch, docBytes, mediaBytes }
storage: users/{uid}/sync-media/{sha256}      (immutable, content-addressed)
```
Every write sets `updatedAt = serverTimestamp()` and `deviceId`; tombstones also get `purgeAt` (TTL). Pulls: `orderBy(updatedAt).orderBy(__name__).startAfter(cursor).limit(300)`, `Source.server`.

## Rules

- Deletion wins (local or remote); otherwise last writer wins per document.
- A chat tombstone covers its messages; message docs of a deleted chat are hard-deleted.
- Entities deleted before they ever reached the server produce no request.
- Remote changes for the open chat go to `sync_inbox` and are applied by `SyncController` when it closes; a message still settling in the open chat is pushed ≥8 s later.
- `wipeEpoch` increases on "delete everywhere"; devices with a lower known epoch wipe their local chats on their next sync. Enabling sync adopts the current epoch first.

## When sync runs (`SyncController`)

App start / resume (≥5 min since last success), 10 s after a local chat write, every 3 min if the queue is non-empty, on connectivity regained, on app pause with queued work, and on "Sync now". Wi-Fi-only blocks all transfers on metered networks. There are no snapshot listeners.

## Known follow-ups

- Media blobs orphaned by message deletes are not garbage-collected yet (needs a server-side refcount or periodic sweep).
- Background completions (`SendService._persistBackgroundCompletion`) for a chat that is not open could, in a narrow race with another device writing to the same chat, overwrite messages merged meanwhile. Pinning such chats in `OpenConversationTracker` closes the gap.
- Titles are not re-deduplicated after merge (two devices may each have a "New Chat").
- RAG documents and semantic memories stay local (out of scope for this phase).
