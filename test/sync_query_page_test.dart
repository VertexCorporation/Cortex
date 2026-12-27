import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cortex/sync/query_page.dart';
import 'package:cortex/sync/preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final page = SyncQueryPage('vertex-ai-1618', 'owner', 'syncMessages');
  const parent = 'projects/vertex-ai-1618/databases/(default)/documents/users/owner';
  test('Firestore resume is exclusive on time and document reference', () {
    final q = page.body(const SyncCursor(1234567, 'm1'), 30)['structuredQuery'] as Map;
    expect(page.endpoint.host, 'firestore.googleapis.com');
    expect(page.endpoint.path, '/v1/$parent:runQuery');
    expect(q['startAt'], {
      'before': false,
      'values': [
        {'timestampValue': '1970-01-01T00:00:01.234567Z'},
        {'referenceValue': '$parent/syncMessages/m1'},
      ],
    });
    expect((page.body(null, 30)['structuredQuery'] as Map).containsKey('startAt'), false);
  });
  test('typed sync rows retain nested fields and microseconds', () {
    final row = page.decode([{
      'document': {
        'name': '$parent/syncMessages/m1',
        'fields': {
          'updatedAt': {'timestampValue':'1970-01-01T00:00:01.234567Z'},
          'media': {'arrayValue': {'values': [
            {'mapValue': {'fields': {'size': {'integerValue':'123'}}}}
          ]}},
        },
      },
    }]).single;
    expect(row.id, 'm1');
    expect((row.data['updatedAt'] as Timestamp).microsecondsSinceEpoch, 1234567);
    expect(row.data['media'], [{'size': 123}]);
    expect(page.decode([{'readTime': '2026-12-27T00:00:00Z'}]), isEmpty);
  });
  test('never advance on missing data, another owner or invalid cursor', () {
    expect(() => page.decode([]), throwsFormatException);
    expect(() => page.decode([{'error': {}}]), throwsFormatException);
    expect(() => page.decode([{'document': {'name':'other/syncMessages/m1'}}]), throwsFormatException);
    expect(() => page.body(const SyncCursor(1,'a/b'), 10), throwsFormatException);
    expect(() => SyncQueryPage('vertex-ai-1618','owner','sessions'), throwsFormatException);
  });
}
