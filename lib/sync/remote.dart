// lib/sync/remote.dart
//
// Server side of cloud sync. The engine only talks to [SyncRemote], so the
// Firestore/Cloud Storage implementation below can be swapped (e.g. media on
// Cloudflare R2 behind Fulcrum-signed URLs) without touching sync logic.
//
// Data layout (all owner-only, see docs/sync/firestore.rules):
//   users/{uid}/syncConversations/{conversationId}
//   users/{uid}/syncMessages/{messageUuid}
//   users/{uid}/syncState/state      { wipeEpoch, docBytes, mediaBytes }
//   Storage: users/{uid}/sync-media/{sha256}
//
// Cost rules followed here:
//   * no snapshot listeners: delta pulls are one-shot paged queries;
//   * every document write carries a server `updatedAt`, which is the only
//     field delta queries filter on (single-field index, no composite index);
//   * tombstones carry `purgeAt` so a Firestore TTL policy removes them later;
//   * media is content-addressed, so the same file is uploaded once.

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'codec.dart';
import 'preferences.dart';

class RemoteDoc {
  const RemoteDoc(this.id, this.data, this.updatedAtMicros);
  final String id;
  final Map<String, Object?> data;
  final int updatedAtMicros;

  String? get deviceId => data['deviceId'] as String?;
  bool get deleted => data['deleted'] == true;
}

class RemotePage {
  const RemotePage(this.docs, {required this.hasMore});
  final List<RemoteDoc> docs;
  final bool hasMore;
}

class RemoteState {
  const RemoteState({
    this.wipeEpoch = 0,
    this.docBytes = 0,
    this.mediaBytes = 0,
  });
  final int wipeEpoch;
  final int docBytes;
  final int mediaBytes;
}

/// One document mutation. `data == null` means a hard delete.
class RemoteWrite {
  const RemoteWrite.set(this.collection, this.id, Map<String, Object?> this.data);
  const RemoteWrite.delete(this.collection, this.id) : data = null;

  final String collection;
  final String id;
  final Map<String, Object?>? data;
}

/// Errors the engine must not retry blindly (auth, rules, quota).
class SyncPermanentError implements Exception {
  SyncPermanentError(this.message);
  final String message;
  @override
  String toString() => 'SyncPermanentError: $message';
}

abstract class SyncRemote {
  static const String conversations = 'syncConversations';
  static const String messages = 'syncMessages';

  Future<RemoteState> readState();

  Future<void> commit(
    List<RemoteWrite> writes, {
    int docBytesDelta = 0,
    int mediaBytesDelta = 0,
  });

  Future<RemotePage> pull(String collection, SyncCursor? after, {int limit});

  String mediaPathFor(String sha256);

  Future<bool> mediaExists(String remotePath);

  Future<void> uploadMedia(File file, String remotePath, String mime);

  Future<void> downloadMedia(String remotePath, File destination);

  /// Deletes this account's synced chats and media. With [wipeEverywhere]
  /// the wipe epoch is bumped so every other device clears its local copy.
  Future<void> deleteCloudData({required bool wipeEverywhere});
}

class FirestoreSyncRemote implements SyncRemote {
  FirestoreSyncRemote({
    required this.uid,
    required this.deviceId,
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final String uid;
  final String deviceId;
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;

  /// Tombstones are kept long enough for rarely-used devices to see them.
  static const Duration tombstoneRetention = Duration(days: 120);
  static const int _batchLimit = 400;
  // Firestore rejects commits over 10 MiB; stay well below.
  static const int _batchBytes = 6 * 1024 * 1024;

  DocumentReference<Map<String, dynamic>> get _stateRef =>
      _db.collection('users').doc(uid).collection('syncState').doc('state');

  CollectionReference<Map<String, dynamic>> _col(String name) =>
      _db.collection('users').doc(uid).collection(name);

  @override
  Future<RemoteState> readState() async {
    final snap = await _guard(
      () => _stateRef.get(const GetOptions(source: Source.server)),
    );
    final data = snap.data() ?? const <String, dynamic>{};
    return RemoteState(
      wipeEpoch: (data['wipeEpoch'] as num?)?.toInt() ?? 0,
      docBytes: (data['docBytes'] as num?)?.toInt() ?? 0,
      mediaBytes: (data['mediaBytes'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> commit(
    List<RemoteWrite> writes, {
    int docBytesDelta = 0,
    int mediaBytesDelta = 0,
  }) async {
    if (writes.isEmpty && docBytesDelta == 0 && mediaBytesDelta == 0) return;
    final purgeAt = Timestamp.fromDate(
      DateTime.now().toUtc().add(tombstoneRetention),
    );
    // Split by count and by approximate payload size.
    final chunks = <List<RemoteWrite>>[];
    var current = <RemoteWrite>[];
    var currentBytes = 0;
    for (final w in writes) {
      final size = w.data == null ? 64 : SyncCodec.approximateBytes(w.data!);
      if (current.isNotEmpty &&
          (current.length >= _batchLimit ||
              currentBytes + size > _batchBytes)) {
        chunks.add(current);
        current = [];
        currentBytes = 0;
      }
      current.add(w);
      currentBytes += size;
    }
    if (current.isNotEmpty || chunks.isEmpty) chunks.add(current);

    var first = true;
    for (final chunk in chunks) {
      final batch = _db.batch();
      for (final w in chunk) {
        final ref = _col(w.collection).doc(w.id);
        final data = w.data;
        if (data == null) {
          batch.delete(ref);
        } else {
          batch.set(ref, {
            ...data,
            'updatedAt': FieldValue.serverTimestamp(),
            'deviceId': deviceId,
            if (data['deleted'] == true) 'purgeAt': purgeAt,
          });
        }
      }
      // The usage counter rides along with the first batch: one extra write
      // per push instead of one per document.
      if (first && (docBytesDelta != 0 || mediaBytesDelta != 0)) {
        batch.set(
          _stateRef,
          {
            'docBytes': FieldValue.increment(docBytesDelta),
            'mediaBytes': FieldValue.increment(mediaBytesDelta),
          },
          SetOptions(merge: true),
        );
      }
      first = false;
      await _guard(batch.commit);
    }
  }

  @override
  Future<RemotePage> pull(
    String collection,
    SyncCursor? after, {
    int limit = 300,
  }) async {
    Query<Map<String, dynamic>> q = _col(collection)
        .orderBy('updatedAt')
        .orderBy(FieldPath.documentId)
        .limit(limit);
    if (after != null) {
      q = q.startAfter([
        Timestamp.fromMicrosecondsSinceEpoch(after.updatedAtMicros),
        after.docId,
      ]);
    }
    final snap = await _guard(
      () => q.get(const GetOptions(source: Source.server)),
    );
    final docs = <RemoteDoc>[];
    for (final d in snap.docs) {
      final ts = d.data()['updatedAt'];
      if (ts is! Timestamp) continue; // pending server timestamp
      docs.add(RemoteDoc(d.id, d.data(), ts.microsecondsSinceEpoch));
    }
    return RemotePage(docs, hasMore: snap.docs.length >= limit);
  }

  @override
  String mediaPathFor(String sha256) => 'users/$uid/sync-media/$sha256';

  @override
  Future<bool> mediaExists(String remotePath) async {
    try {
      await _storage.ref(remotePath).getMetadata();
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return false;
      rethrow;
    }
  }

  @override
  Future<void> uploadMedia(File file, String remotePath, String mime) async {
    await _storage.ref(remotePath).putFile(
          file,
          SettableMetadata(
            contentType: mime,
            cacheControl: 'private, max-age=31536000, immutable',
          ),
        );
  }

  @override
  Future<void> downloadMedia(String remotePath, File destination) async {
    await destination.parent.create(recursive: true);
    final tmp = File('${destination.path}.part');
    await _storage.ref(remotePath).writeToFile(tmp);
    await tmp.rename(destination.path);
  }

  @override
  Future<void> deleteCloudData({required bool wipeEverywhere}) async {
    try {
      // Preferred: server-side recursive delete (Fulcrum `syncDeleteCloudData`).
      await _functions
          .httpsCallable(
            'syncDeleteCloudData',
            options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
          )
          // `dynamic`: platform channels return Map<Object?, Object?>.
          .call<dynamic>({'wipeEverywhere': wipeEverywhere});
      return;
    } on FirebaseFunctionsException catch (e) {
      if (e.code != 'not-found' && e.code != 'unimplemented') rethrow;
      // The callable is not deployed yet: fall back to client-side deletion.
    }
    await _clientSideDelete(wipeEverywhere: wipeEverywhere);
  }

  Future<void> _clientSideDelete({required bool wipeEverywhere}) async {
    for (final name in [SyncRemote.messages, SyncRemote.conversations]) {
      while (true) {
        final snap = await _guard(
          () => _col(name)
              .limit(_batchLimit)
              .get(const GetOptions(source: Source.server)),
        );
        if (snap.docs.isEmpty) break;
        final batch = _db.batch();
        for (final d in snap.docs) {
          batch.delete(d.reference);
        }
        await _guard(batch.commit);
      }
    }
    try {
      final listing = await _storage.ref('users/$uid/sync-media').listAll();
      for (final item in listing.items) {
        await item.delete();
      }
    } on FirebaseException catch (_) {
      // Nothing uploaded yet.
    }
    await _guard(
      () => _stateRef.set({
        'docBytes': 0,
        'mediaBytes': 0,
        if (wipeEverywhere) 'wipeEpoch': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );
  }

  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' ||
          e.code == 'unauthenticated' ||
          e.code == 'resource-exhausted' ||
          e.code == 'invalid-argument') {
        throw SyncPermanentError('${e.code}: ${e.message}');
      }
      rethrow;
    }
  }
}
