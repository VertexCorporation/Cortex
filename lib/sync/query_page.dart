// Wire format for Firestore runQuery. Only the two owner-scoped sync
// collections are supported. Never accept a document path from a response
// outside the requested account, or advance past an undecodable document.
import 'package:cloud_firestore/cloud_firestore.dart';

import 'preferences.dart';

class SyncQueryPage {
  SyncQueryPage(this.project, this.uid, this.collection) {
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(project) ||
        !_segment(uid) ||
        !const {'syncMessages', 'syncConversations'}.contains(collection)) {
      throw const FormatException('Invalid sync path');
    }
  }

  final String project;
  final String uid;
  final String collection;
  static bool _segment(String s) =>
      s.isNotEmpty && s != '.' && s != '..' && !s.contains('/');
  String get _parent => 'projects/$project/databases/(default)/documents/users/$uid';
  String get _prefix => '$_parent/$collection/';
  Uri get endpoint => Uri.https('firestore.googleapis.com', '/v1/$_parent:runQuery');

  Map<String, Object> body(SyncCursor? cursor, int limit) {
    if (cursor != null && !_segment(cursor.docId)) {
      throw const FormatException('Invalid sync cursor');
    }
    return {
      'structuredQuery': {
        'from': [{'collectionId': collection}],
        'orderBy': [
          for (final key in ['updatedAt', '__name__'])
            {'field': {'fieldPath': key}, 'direction': 'ASCENDING'},
        ],
        if (cursor != null)
          'startAt': {
            'before': false,
            'values': [
              {'timestampValue': DateTime.fromMicrosecondsSinceEpoch(
                cursor.updatedAtMicros, isUtc: true,
              ).toIso8601String()},
              {'referenceValue': '$_prefix${cursor.docId}'},
            ],
          },
        'limit': limit,
      },
    };
  }

  static Object? _value(Object? raw) {
    final value = raw as Map;
    if (value.containsKey('nullValue')) return null;
    if (value.containsKey('stringValue')) return value['stringValue'] as String;
    if (value.containsKey('booleanValue')) return value['booleanValue'] as bool;
    if (value.containsKey('integerValue')) return int.parse(value['integerValue'] as String);
    if (value.containsKey('doubleValue')) return (value['doubleValue'] as num).toDouble();
    if (value.containsKey('timestampValue')) {
      return Timestamp.fromDate(DateTime.parse(value['timestampValue'] as String));
    }
    if (value.containsKey('arrayValue')) {
      return ((value['arrayValue']['values'] as List?) ?? const []).map(_value).toList();
    }
    if (value.containsKey('mapValue')) {
      return _fields(value['mapValue']['fields'] as Map? ?? const {});
    }
    throw const FormatException('Unsupported sync field');
  }

  static Map<String, Object?> _fields(Map fields) =>
      {for (final key in fields.keys) key as String: _value(fields[key])};

  List<({String id, Map<String, Object?> data})> decode(List rows) {
    if (rows.isEmpty) throw const FormatException('Missing query response');
    final result = <({String id, Map<String, Object?> data})>[];
    for (final row in rows) {
      if (row['error'] != null) throw const FormatException('Query failed');
      final doc = row['document'];
      if (doc == null && row['readTime'] != null) continue;
      final path = doc['name'] as String;
      if (!path.startsWith(_prefix) || !_segment(path.substring(_prefix.length))) {
        throw const FormatException('Unexpected sync path');
      }
      final data = _fields(doc['fields'] as Map);
      if (data['updatedAt'] is! Timestamp) throw const FormatException('Missing time');
      result.add((id: path.substring(_prefix.length), data: data));
    }
    return result;
  }
}
