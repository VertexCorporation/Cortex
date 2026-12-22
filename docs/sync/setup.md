# Cloud sync — one-time project setup

1. **Dependencies**: `flutter pub get` (adds `firebase_storage`, `connectivity_plus`), then `cd ios && pod install`.
2. **Localizations**: `flutter gen-l10n` (new `dataSync*` keys in `app_en.arb` / `app_tr.arb`).
3. **Storage bucket**: make sure the Firebase project has a default Cloud Storage bucket and that `firebase_options.dart` / `GoogleService-Info.plist` / `google-services.json` contain `storageBucket`.
4. **Rules**: merge `firestore.rules` and `storage.rules` from this folder into the project's rules and deploy.
5. **TTL for tombstones** (deleted chats/messages are removed ~120 days after deletion):
   ```
   gcloud firestore fields ttls update purgeAt --collection-group=syncConversations --enable-ttl
   gcloud firestore fields ttls update purgeAt --collection-group=syncMessages --enable-ttl
   ```
6. **Index exemptions** (cuts index storage; only `updatedAt` is queried):
   exempt `text`, `webSearchSources`, `toolSteps`, `media`, `urls` in `syncMessages` from single-field indexing.
7. **Fulcrum**: add `fulcrum/syncDeleteCloudData.js`, export it, wire `deleteSyncData(uid)` into account deletion, deploy. Until it is deployed the app falls back to deleting from the client (slower, same result).
8. **App Check**: the Storage SDK sends App Check tokens automatically once App Check is active (already set up in `AppBootstrap`).
