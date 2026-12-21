// Fulcrum: callable used by Cortex Settings > Data & Sync.
//   { wipeEverywhere: false } -> delete the cloud copy only
//   { wipeEverywhere: true }  -> also bump wipeEpoch so every device clears
//                                its local history on its next sync
// Wrap with the project's shared https.js helpers (App Check observation)
// like the other Cortex-facing callables, and export from index.js.
//
// Also call deleteSyncData(uid) from the account-deletion flow
// (requestAccountDeletion) so synced chats never outlive the account.

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');

async function deleteSyncData(uid, { wipeEverywhere = false } = {}) {
  const db = getFirestore();
  const userRef = db.collection('users').doc(uid);
  // recursiveDelete pages internally (BulkWriter); deletes are the cheapest
  // Firestore operation ($0.01 / 100k at list price).
  await db.recursiveDelete(userRef.collection('syncMessages'));
  await db.recursiveDelete(userRef.collection('syncConversations'));
  await getStorage().bucket().deleteFiles({ prefix: `users/${uid}/sync-media/` });
  await userRef.collection('syncState').doc('state').set(
    {
      docBytes: 0,
      mediaBytes: 0,
      updatedAt: FieldValue.serverTimestamp(),
      ...(wipeEverywhere ? { wipeEpoch: FieldValue.increment(1) } : {}),
    },
    { merge: true },
  );
}

exports.syncDeleteCloudData = onCall(
  { timeoutSeconds: 540, memory: '512MiB' },
  async (request) => {
    const uid = request.auth && request.auth.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'Sign in required.');
    const wipeEverywhere = request.data && request.data.wipeEverywhere === true;
    await deleteSyncData(uid, { wipeEverywhere });
    return { ok: true };
  },
);

exports.deleteSyncData = deleteSyncData;
