import '../api.dart';

/// Catalog order breaks ties. Offline selection only sees installed variants.
/// An empty local set is distinct from a set without image support.
String? selectVariantId(
  List<dynamic> variants, {
  required bool offline,
  required bool Function(dynamic id) downloaded,
  required bool visual,
  required String visionUnavailable,
}) {
  final available = offline
      ? variants.where((v) => downloaded(v['id'])).toList()
      : variants;
  if (available.isEmpty) return null;
  if (visual) {
    final vision = available.firstWhere(
      (v) => v['modalities']?['image'] == true,
      orElse: () => null,
    );
    if (vision == null) {
      throw ApiException(visionUnavailable, code: 'VISION_UNAVAILABLE');
    }
    return vision['id'];
  }

  final preferred = available.firstWhere(
    (v) {
      final id = v['id'].toString().toLowerCase();
      final tier = v['tier']?.toString().toLowerCase() ?? 'free';
      return !id.contains('guard') && tier != 'premium';
    },
    orElse: () => available.first,
  );
  return preferred['id'];
}
