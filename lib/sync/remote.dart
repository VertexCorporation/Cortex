import 'package:cortex/chat/flux.dart';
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

import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart' show PlatformException;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'codec.dart';
import 'preferences.dart';
import 'query_page.dart';
import 'package:dio/dio.dart';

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
  const RemoteWrite.set(
    this.collection,
    this.id,
    Map<String, Object?> this.data,
  );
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
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _storage = storage ?? FirebaseStorage.instance,
       _functions =
           functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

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
    final snap = await _guard('read-state',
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
      if (isFluxId(w.id) || isFluxId(w.data?['conversationId'] as String?)) {
        throw SyncPermanentError('private-conversation');
      }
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
      try {
        await _guard('commit', () => _commitChunk(chunk, first, docBytesDelta, mediaBytesDelta, purgeAt), report: false);
      } catch (error) {
        final code = error is FirebaseException ? error.code
            : error is SyncPermanentError ? error.message
            : error is PlatformException ? 'platform' : 'other';
        unawaited(reportFailure('commit', code,
            nativeCollection: chunk.isEmpty ? null : chunk.first.collection));
        rethrow;
      }
      first = false;
    }
  }

  Future<void> _commitChunk(List<RemoteWrite> chunk, bool first,
      int docBytesDelta, int mediaBytesDelta, Timestamp purgeAt) async {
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
      batch.set(_stateRef, {
        'docBytes': FieldValue.increment(docBytesDelta),
        'mediaBytes': FieldValue.increment(mediaBytesDelta),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  // A plugin-level query error must not permanently prevent the outbox
  // from draining. Retry read-only pages over the same Firestore database,
  // with the same end-user credentials and security rules. Never replay writes.
  // Avoid repeating a failing native query on every page of a large sync.
  // A fresh account binding starts with the native SDK again.
  final _restCollections = <String>{};

  Future<RemotePage> _pullViaRest(
    String collection, SyncCursor? after, int limit,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || user.uid != uid) {
      throw SyncPermanentError('unauthenticated');
    }
    final page = SyncQueryPage(_db.app.options.projectId, uid, collection);
    final token = await user.getIdToken();
    final check = await FirebaseAppCheck.instance.getToken();
    if (token == null || token.isEmpty || check == null || check.isEmpty ||
        FirebaseAuth.instance.currentUser?.uid != uid) {
      throw SyncPermanentError('unauthenticated');
    }
    final client = Dio(BaseOptions(
      followRedirects: false,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
    ));
    try {
      final response = await client.postUri<List<dynamic>>(
        page.endpoint,
        data: page.body(after, limit),
        options: Options(headers: {
          'Authorization': 'Bearer $token',
          'X-Firebase-AppCheck': check,
        }),
      );
      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        throw SyncPermanentError('unauthenticated');
      }
      final docs = [
        for (final row in page.decode(response.data!))
          RemoteDoc(row.id, row.data, (row.data['updatedAt'] as Timestamp).microsecondsSinceEpoch),
      ];
      return RemotePage(docs, hasMore: docs.length >= limit);
    } on FormatException {
      throw SyncPermanentError('invalid-argument');
    } on TypeError {
      throw SyncPermanentError('invalid-argument');
    } on DioException catch (e) {
      // Never expose a request object containing auth headers to a caller.
      throw SyncPermanentError(switch (e.response?.statusCode) {
        401 => 'unauthenticated',
        403 => 'permission-denied',
        429 => 'resource-exhausted',
        400 => 'invalid-argument',
        _ => 'unavailable',
      });
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<RemotePage> pull(
    String collection,
    SyncCursor? after, {
    int limit = 300,
  }) async {
    Future<RemotePage> restPage() async {
      try {
        final page = await _pullViaRest(collection, after, limit);
        _restCollections.add(collection);
        return page;
      } on SyncPermanentError catch (e) {
        _restCollections.remove(collection);
        unawaited(reportFailure('pull', e.message));
        rethrow;
      } on FirebaseException catch (e) {
        _restCollections.remove(collection);
        unawaited(reportFailure('pull', e.code));
        rethrow;
      } catch (_) {
        _restCollections.remove(collection);
        unawaited(reportFailure('pull', 'other'));
        rethrow;
      }
    }

    // Record the original SDK failure even when the secondary read succeeds.
    // No exception text, document IDs or cursor values leave the device.
    void reportNative(String code) {
      unawaited(reportFailure('pull', code,
          nativeCollection: collection, hasCursor: after != null));
    }

    if (_restCollections.contains(collection)) return restPage();
    late final QuerySnapshot<Map<String, dynamic>> snap;
    try {
      // Firestore already appends __name__ ASC for an ascending index.
      // Only encode a document ID in the platform channel for a resume cursor.
      Query<Map<String, dynamic>> q = _col(collection).orderBy('updatedAt');
      if (after != null) {
        q = q.orderBy(FieldPath.documentId).startAfter([
          Timestamp.fromMicrosecondsSinceEpoch(after.updatedAtMicros),
          after.docId,
        ]);
      }
      snap = await _guard('pull',
        () => q.limit(limit).get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 15)),
        report: false,
      );
    } on SyncPermanentError catch (e) {
      reportNative(e.message);
      rethrow;
    } on FirebaseException catch (e) {
      reportNative(e.code);
      return restPage();
    } on TimeoutException {
      reportNative('timeout');
      return restPage();
    } on PlatformException {
      reportNative('platform');
      return restPage();
    }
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
      unawaited(reportFailure('upload', e.code));
      rethrow;
    }
  }

  @override
  Future<void> uploadMedia(File file, String remotePath, String mime) async {
    try {
      await _storage.ref(remotePath).putFile(
          file,
          SettableMetadata(
            contentType: mime,
            cacheControl: 'private, max-age=31536000, immutable',
          ),
        );
    } on FirebaseException catch (e) {
      // Sync media is immutable. Another device may have uploaded the
      // identical content between the metadata probe and this create.
      if (e.code == 'unauthorized' && await mediaExists(remotePath)) return;
      unawaited(reportFailure('upload', e.code));
      rethrow;
    }
  }

  @override
  Future<void> downloadMedia(String remotePath, File destination) async {
    await destination.parent.create(recursive: true);
    final tmp = File('${destination.path}.part');
    try {
      await _storage.ref(remotePath).writeToFile(tmp);
    } on FirebaseException catch (e) {
      unawaited(reportFailure('download', e.code));
      rethrow;
    }
    await tmp.rename(destination.path);
  }

  @override
  Future<void> deleteCloudData({required bool wipeEverywhere}) async {
    final result = await _functions
        .httpsCallable(
          'syncDeleteCloudData',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
        )
        .call<dynamic>({'wipeEverywhere': wipeEverywhere, 'expectedUid': uid});
    final data = result.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('Cloud deletion was not confirmed');
    }
  }

  final _reported = <String>{};

  Future<void> reportFailure(
    String stage,
    String code, {
    String? nativeCollection,
    bool hasCursor = false,
  }) async {
    final native = (stage == 'pull' || stage == 'commit') &&
        (nativeCollection == SyncRemote.messages ||
            nativeCollection == SyncRemote.conversations);
    final sample = native ? '$stage/$nativeCollection/$hasCursor' : stage;
    if (!_reported.add(sample)) return;
    try {
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;
      const allowed = {'permission-denied', 'unauthenticated', 'unauthorized',
        'unavailable', 'deadline-exceeded', 'failed-precondition',
        'invalid-argument', 'resource-exhausted', 'object-not-found',
        'sqlite', 'media-size'};
      const additionalCodes = {
        'unknown', 'internal', 'aborted', 'cancelled', 'data-loss',
        'not-found', 'out-of-range', 'already-exists', 'unimplemented',
        'platform', 'timeout',
      };
      await _functions.httpsCallable('reportSyncFailure').call<dynamic>({
        'stage': stage, 'code': allowed.contains(code) ? code : 'other',
        if (native) ...{
          'source': 'native',
          'collection': nativeCollection,
          'cursor': hasCursor,
          'nativeCode': allowed.contains(code) || additionalCodes.contains(code)
              ? code
              : 'other',
        },
      });
    } catch (_) {
      // Diagnostic availability never changes the sync result.
    }
  }

  Future<T> _guard<T>(String stage, Future<T> Function() op, {bool report = true}) async {
    try {
      try {
        return await op();
      } on FirebaseException catch (error) {
        // Only explicit rejections are safe to retry. Never replay a batch
        // after an ambiguous network failure (it contains increments).
        if (error.code != 'permission-denied' && error.code != 'unauthenticated') rethrow;
        final user = FirebaseAuth.instance.currentUser;
        if (user == null || user.uid != uid || user.isAnonymous) rethrow;
        await user.getIdToken(true);
        try {
          await FirebaseAppCheck.instance.getToken(true);
        } on FirebaseException {
          // Auth can recover even on platforms without App Check.
        }
        if (FirebaseAuth.instance.currentUser?.uid != uid) rethrow;
        return await op();
      }
    } on FirebaseException catch (e) {
      if (report) unawaited(reportFailure(stage, e.code));
      if (e.code == 'permission-denied' ||
          e.code == 'unauthenticated' ||
          e.code == 'resource-exhausted' ||
          e.code == 'invalid-argument') {
        throw SyncPermanentError(e.code);
      }
      rethrow;
    }
  }
}
