import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'space/source.dart';
import 'space/store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text("Cortex source test"))));
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      final db = await openDatabase(inMemoryDatabasePath);
      await db.execute('CREATE TABLE conversations(id TEXT, ownerUid TEXT, title TEXT)');
      await db.execute('CREATE TABLE messages(id INTEGER PRIMARY KEY, conversationId TEXT, photoPath TEXT, text TEXT, ts INTEGER, isUser INTEGER)');
      await db.execute("INSERT INTO conversations VALUES ('chat','tester','Chat')");
      final prefs = await SharedPreferences.getInstance();
      final store = SpaceStore(db, prefs, 'tester', (path) async => File(path));
      if (prefs.getBool('picked') != true) {
        for (final id in ['Alpha','Beta']) {
          print('PROBE: pick $id');
          final r = id == 'Alpha'
             ? await FilePicker.pickFiles(allowMultiple: true)
             : await FilePicker.pickFiles(allowMultiple: true, type: FileType.custom, allowedExtensions: ['pdf']);
          final file = r!.files.single;
          if (file.name != '$id.pdf') throw StateError(file.name);
          final copy = id == 'Alpha' ? File(file.path!) :
              await File(file.path!).copy('${(await getDatabasesPath())}/durable.pdf');
          await SpaceSource.remember(copy.path, file.identifier);
          if (SpaceSource.uri(prefs, copy.path) == null) throw StateError('no source');
          if (id == 'Alpha') {
            await store.add([copy.path]);
            await store.hide((await store.load()).single);
            if (!await copy.exists() || (await store.load()).isNotEmpty) throw StateError('hide');
          } else {
            await prefs.setString('chatPath', copy.path);
          }
          await Future.delayed(const Duration(milliseconds: 600));
        }
        await prefs.setBool('picked',true);
      }
      final local = prefs.getString('chatPath')!;
      await db.insert('messages',{'photoPath':local,'conversationId':'chat','isUser':1,'ts':1});
      if ((await store.load()).single.path != local) throw StateError('chat missing');
      print('PROBE: visible');
      for (int i=0;i<55;i++) {
        await Future.delayed(const Duration(seconds:1));
        if ((await store.load()).isEmpty && await File(local).exists()) {
          print('PROBE: PASS');
          return;
        }
      }
      throw StateError('deleted source remained visible');
    } catch(e,st) {
      print('PROBE: ERROR $e $st');
    }
  });
}
