part of '../document_artifacts.dart';

// ---------------------------------------------------------------------------
// XLSX
// ---------------------------------------------------------------------------

Future<void> _writeXlsx(File output, Map<String, dynamic> args) async {
  final workbook = excel.Excel.createExcel();
  final sheets = _mapList(args['sheets']);

  if (sheets.isEmpty) {
    final sheet = workbook['Sheet1'];
    final rows = _rowList(args['rows']);
    if (rows.isEmpty) {
      final content = (args['content'] ?? '').toString();
      if (content.isNotEmpty) {
        sheet.updateCell(
          excel.CellIndex.indexByString('A1'),
          excel.TextCellValue(content),
        );
      }
    } else {
      for (final row in rows) {
        sheet.appendRow(row.map(_excelValue).toList());
      }
    }
  } else {
    var first = true;
    for (final spec in sheets) {
      final name = _safeSheetName((spec['name'] ?? 'Sheet').toString());
      final sheet = workbook[name];
      for (final row in _rowList(spec['rows'])) {
        sheet.appendRow(row.map(_excelValue).toList());
      }
      if (first) {
        workbook.setDefaultSheet(name);
        first = false;
      }
    }
    if (workbook.tables.length > 1 &&
        workbook.tables.containsKey('Sheet1') &&
        !sheets.any(
          (spec) =>
              _safeSheetName((spec['name'] ?? 'Sheet').toString()) ==
              'Sheet1',
        )) {
      workbook.delete('Sheet1');
    }
  }

  final bytes = workbook.save();
  if (bytes == null) throw StateError('Excel encoder returned no bytes.');
  await output.writeAsBytes(bytes, flush: true);
}

Future<void> _editXlsx(
  File source,
  File output,
  List<Map<String, dynamic>> operations,
) async {
  final workbook = excel.Excel.decodeBytes(await source.readAsBytes());

  for (final operation in operations) {
    final type = operation['type']?.toString() ?? '';
    final requestedSheet = operation['sheet']?.toString();
    final sheetName = requestedSheet != null && requestedSheet.isNotEmpty
        ? requestedSheet
        : workbook.tables.keys.firstOrNull;
    if (sheetName == null || !workbook.tables.containsKey(sheetName)) {
      throw ArgumentError(
        'Sheet not found: ${requestedSheet ?? '(default)'}',
      );
    }
    final sheet = workbook[sheetName];

    if (type == 'set_cell') {
      final cell = (operation['cell'] ?? '').toString().toUpperCase();
      if (!RegExp(r'^[A-Z]{1,3}[1-9][0-9]*$').hasMatch(cell)) {
        throw ArgumentError('Invalid Excel cell reference: $cell');
      }
      final index = excel.CellIndex.indexByString(cell);
      if (index.rowIndex >= 10000 || index.columnIndex >= 256) {
        throw ArgumentError(
          'Cell exceeds the mobile editing limit (10000 rows, 256 columns).',
        );
      }
      sheet.updateCell(index, _excelValue(operation['value']));
    } else if (type == 'append_row') {
      sheet.appendRow(
        _dynamicList(operation['values']).map(_excelValue).toList(),
      );
    } else if (type == 'replace_text') {
      final find = (operation['find'] ?? '').toString();
      final replace = (operation['replace'] ?? '').toString();
      if (find.isEmpty) continue;
      for (final row in sheet.rows) {
        for (final cell in row) {
          if (cell == null || cell.value is! excel.TextCellValue) continue;
          final text = cell.value.toString();
          if (!text.contains(find)) continue;
          cell.value = excel.TextCellValue(
            operation['replace_all'] == false
                ? _replaceFirst(text, find, replace)
                : text.replaceAll(find, replace),
          );
        }
      }
    } else {
      throw ArgumentError('XLSX edit operation not supported: $type');
    }
  }

  final bytes = workbook.save();
  if (bytes == null) throw StateError('Excel encoder returned no bytes.');
  await output.writeAsBytes(bytes, flush: true);
}

excel.CellValue _excelValue(dynamic value) {
  if (value is bool) return excel.BoolCellValue(value);
  if (value is int) return excel.IntCellValue(value);
  if (value is double) return excel.DoubleCellValue(value);
  if (value is num) return excel.DoubleCellValue(value.toDouble());
  return excel.TextCellValue(value?.toString() ?? '');
}

String _safeSheetName(String input) {
  var result = input.replaceAll(RegExp(r'[\\/*?:\[\]]'), '_').trim();
  if (result.isEmpty) result = 'Sheet';
  if (result.length > 31) result = result.substring(0, 31);
  return result;
}
