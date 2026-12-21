# Cloud Sync Architecture (Data & Sync)

Opt-in hybrid storage: SQLite on the device stays the source of truth for the UI; an account's chats can additionally be mirrored to Firestore (+ media in Cloud Storage) and pulled onto other devices. Cost analysis and alternatives: `docs/sync/maliyet-analizi.md`. Project setup (rules, TTL, Fulcrum callable): `docs/sync/setup.md`.

## Files (`lib/sync/`)

| File | Responsibility |
|---|---|
| `schema.dart` | `SyncSchema` — sync tables, change-capture triggers, `message_meta` ordering, sync part of the v15 migration |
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
- **Schema version 15.** Two different schemas were built as version 14: one added `conversations.ownerUid` with `idx_conversations_owner` and `idx_messages_ts`, the other the sync tables and `createdAt`/`updatedAt`. v15 contains both. `DbHelper._migrateTo15` therefore never trusts the number 14: it checks columns with `PRAGMA table_info` and adds only what is missing. `_onCreate` must produce the same schema (`test/chat_db_schema_v15_test.dart` compares them). The next schema change needs version 16; never change what an existing version means.
- **Back-fill** of `createdAt`, message uuids and `message_meta` runs only when the sync tables are new. In a database that already syncs, it would queue every chat for upload again.
- **`ownerUid`** is written by `saveConversation` and by `SyncEngine` on chats it inserts from the cloud, and read by past-chat recall, Space and memory origins. The migration leaves missing owners NULL: `chat.sqlite` was shared by all accounts on the device, so adopting the file does not prove who wrote a chat. Those chats stay in the inbox and search, but are left out of recall, a signed-in user's Space and memory origins. Remote updates never change the owner of a chat already on the device. It is local only and not part of the sync payload.
- **Sync tables:** `sync_control` (capture on/off + `applying` flag), `sync_outbox` (coalesced durable queue, PK kind+id), `sync_state` (last hash/bytes/tombstone agreed with the server), `sync_inbox` (remote changes parked for the open chat), `media_blobs`, `remote_media`, `message_meta` (uuid → `createdAt`).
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
- **Chats of another account are never uploaded.** A database can hold them: the legacy `chat.sqlite` was shared by all accounts, and web still shares one file. If `ownerUid` is set and is not the syncing uid, the chat, its messages and its media stay on the device. `SyncEngine._prepare` drops the queued change without a request; the triggers still queue it, because SQLite does not know who is signed in. `_enqueueAllLocal` and `enqueueMessagesWithMedia` do not queue such chats at all.
- Skipping never deletes: a copy that is already in the cloud stays there until the user deletes the chat. Only `upsert` is blocked; deleting such a chat still removes the uploaded copy.
- What the signed-in user writes in another account's chat is not uploaded either: ownership is per chat.
- **Chats with an unknown owner** (`ownerUid` NULL) follow `SyncPreferences.syncUnowned`. The settings screen asks each time the user turns sync on while such chats exist; the answer never changes `ownerUid`. Accounts that had sync on before the question existed keep these chats in sync until they turn it off and on again.

## When sync runs (`SyncController`)

App start / resume (≥5 min since last success), 10 s after a local chat write, every 3 min if the queue is non-empty, on connectivity regained, on app pause with queued work, and on "Sync now". Wi-Fi-only blocks all transfers on metered networks. There are no snapshot listeners.

## Known follow-ups

- The inbox, search, Arts and the data export do not filter by `ownerUid`, so chats of another account in the same database are visible there.
- Web: `sync_outbox` and `sync_state` are shared by all accounts in the browser as well. A change that one account had not uploaded yet is dropped from the queue when another account syncs; it is queued again when the owner turns sync on again or edits the chat.
- Media blobs orphaned by message deletes are not garbage-collected yet (needs a server-side refcount or periodic sweep).
- Background completions (`SendService._persistBackgroundCompletion`) for a chat that is not open could, in a narrow race with another device writing to the same chat, overwrite messages merged meanwhile. Pinning such chats in `OpenConversationTracker` closes the gap.
- Titles are not re-deduplicated after merge (two devices may each have a "New Chat").
- RAG documents and semantic memories stay local (out of scope for this phase).
