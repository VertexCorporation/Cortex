import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cortex/security/media_vault.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late File plain, sealed, output;
  late SecretKey key;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('cortex_media_test');
    plain = File('${root.path}/source');
    sealed = File('${root.path}/stored');
    output = File('${root.path}/cache');
    key = await AesGcm.with256bits().newSecretKey();
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });
  Future<void> save() =>
      MediaCipher.transform(plain, sealed, key, 'item.jpg', decrypt: false);
  Future<void> read({String name = 'item.jpg', SecretKey? other}) =>
      MediaCipher.transform(sealed, output, other ?? key, name, decrypt: true);

  for (final size in [0, 1, MediaCipher.block, MediaCipher.block + 77]) {
    test('media roundtrip $size bytes', () async {
      final data = Uint8List.fromList(List.generate(size, (i) => i % 251));
      await plain.writeAsBytes(data);
      await save();
      expect(await MediaCipher.sealed(sealed), true);
      expect(await MediaCipher.preview(sealed, key, 'item.jpg'), data);
      expect(await root.list().length, 2);
      await read();
      expect(await output.readAsBytes(), data);
      expect(await plain.readAsBytes(), data);
    });
  }

  test('seal a generated artifact in place and reopen', () async {
    await sealed.writeAsString('private document');
    await MediaCipher.transform(sealed, sealed, key, 'item.jpg', decrypt: false);
    expect(await MediaCipher.sealed(sealed), true);
    await read();
    expect(await output.readAsString(), 'private document');
  });

  test('independent saves, accounts and filenames', () async {
    await plain.writeAsString('private image metadata');
    await save();
    final first = await sealed.readAsBytes();
    expect(latin1.decode(first), isNot(contains('private image metadata')));
    await save();
    expect(await sealed.readAsBytes(), isNot(first));
    await expectLater(
      read(other: await AesGcm.with256bits().newSecretKey()),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    await expectLater(
      read(name: 'different.jpg'),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
    expect(await output.exists(), false);
    expect(MediaVault.scope('alice'), isNot(MediaVault.scope('bob')));
  });

  test('partial or damaged files never replace a valid copy', () async {
    await plain.writeAsBytes(Uint8List(MediaCipher.block + 1));
    await save();
    final data = await sealed.readAsBytes();
    await output.writeAsString('keep');
    for (final bytes in [
      data.sublist(0, 12),
      data.sublist(0, data.length - 1),
      [...data, 1],
      Uint8List.fromList(data)..last ^= 1,
    ]) {
      await sealed.writeAsBytes(bytes);
      await expectLater(
        MediaCipher.preview(sealed, key, 'item.jpg'),
        throwsA(anything),
      );
      await expectLater(read(), throwsA(anything));
      expect(await output.readAsString(), 'keep');
      expect(await root.list().length, 3);
    }
  });
}
