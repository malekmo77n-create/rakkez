import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'store.dart';

/// النسخة الاحتياطية: ملف واحد فيه كل حاجة (البيانات + الحلول + الصور + الكتب).
///
/// شكل الملف: سطر البداية، وبعده كل ملف كده:
/// طول الاسم (4 بايت) + الاسم + حجم الملف (8 بايت) + الملف نفسه.
/// وفي الآخر عنصر اسمه END عشان نعرف إن الملف كامل ومش مقطوع.
class Backup {
  static const _magic = 'RAKKEZ-BACKUP-1\n';
  static const _folders = ['answers', 'card_images', 'books', 'ocr'];
  static const _stateName = 'state.json';
  static const _docsMark = '{{DOCS}}';
  static const _ch = MethodChannel('rakkez/pdf');

  static List<int> _head(String name, int size) {
    final n = utf8.encode(name);
    final b = BytesBuilder();
    b.add((ByteData(4)..setUint32(0, n.length)).buffer.asUint8List());
    b.add(n);
    b.add((ByteData(8)..setUint64(0, size)).buffer.asUint8List());
    return b.toBytes();
  }

  /// بيعمل النسخة ويخليه يختار يحفظها فين. بيرجع حجمها بالميجا، أو null لو رجع من غير ما يحفظ.
  static Future<int?> save(AppStore store) async {
    final docs = (await getApplicationDocumentsDirectory()).path;
    final tmp = await getTemporaryDirectory();
    final file = File('${tmp.path}/backup.rakkez');
    try {
      final sink = file.openWrite();
      try {
        sink.add(utf8.encode(_magic));
        final state = utf8.encode((await store.exportState()).replaceAll(docs, _docsMark));
        sink.add(_head(_stateName, state.length));
        sink.add(state);
        for (final folder in _folders) {
          final d = Directory('$docs/$folder');
          if (!d.existsSync()) continue;
          for (final f in d.listSync().whereType<File>()) {
            sink.add(_head('$folder/${f.uri.pathSegments.last}', f.lengthSync()));
            await sink.addStream(f.openRead());
          }
        }
        sink.add(_head('END', 0));
        await sink.flush();
      } finally {
        await sink.close();
      }
      final n = DateTime.now();
      final name = 'rakkez-${n.year}-${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}.rakkez';
      final ok = await _ch.invokeMethod<bool>('saveFile', {'path': file.path, 'name': name}) ?? false;
      return ok ? (file.lengthSync() / 1048576).ceil() : null;
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  /// يختار ملف النسخة. بيرجع مسار نسخة مؤقتة منه، أو null لو رجع.
  static Future<String?> pick() async {
    final tmp = await getTemporaryDirectory();
    final dest = '${tmp.path}/restore.rakkez';
    final r = await _ch.invokeMapMethod<String, dynamic>('pickPdf', {'dest': dest});
    return r == null ? null : dest;
  }

  /// يرجّع كل حاجة من النسخة. الأول بيفك الملف كله ويتأكد إنه سليم،
  /// وبعدها بس بيبدّل البيانات الحالية. لو حصلت مشكلة البيانات القديمة بتفضل زي ما هي.
  static Future<void> restore(AppStore store, String path) async {
    final docs = (await getApplicationDocumentsDirectory()).path;
    final fresh = Directory('$docs/restore_new');
    final old = Directory('$docs/restore_old');
    for (final d in [fresh, old]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
    fresh.createSync(recursive: true);
    final moved = <String>[]; // الفولدرات اللي اتبدّلت
    try {
      final raw = (await _unpack(path, fresh.path)).replaceAll(_docsMark, docs);
      AppStore.checkState(raw);
      final before = await store.exportState();
      old.createSync(recursive: true);
      try {
        for (final f in _folders) {
          final cur = Directory('$docs/$f');
          if (cur.existsSync()) cur.renameSync('${old.path}/$f');
          moved.add(f);
          final next = Directory('${fresh.path}/$f');
          if (next.existsSync()) next.renameSync('$docs/$f');
        }
        await store.importState(raw);
      } catch (_) {
        // نرجّع كل حاجة زي ما كانت
        for (final f in moved) {
          final cur = Directory('$docs/$f');
          if (cur.existsSync()) cur.deleteSync(recursive: true);
          final o = Directory('${old.path}/$f');
          if (o.existsSync()) o.renameSync('$docs/$f');
        }
        await store.importState(before);
        rethrow;
      }
    } finally {
      for (final d in [fresh, old]) {
        try {
          if (d.existsSync()) d.deleteSync(recursive: true);
        } catch (_) {}
      }
      try {
        File(path).deleteSync();
      } catch (_) {}
    }
  }

  /// يفك الملف جوه فولدر، وبيرجع نص البيانات.
  static Future<String> _unpack(String path, String into) async {
    const bad = FormatException('الملف ده مش نسخة من «ركّز» أو ناقص');
    final f = await File(path).open();
    try {
      Future<Uint8List> read(int n) async {
        final b = await f.read(n);
        if (b.length != n) throw bad;
        return b;
      }

      final total = await f.length();
      final magic = utf8.encode(_magic);
      if (total < magic.length || utf8.decode(await read(magic.length), allowMalformed: true) != _magic) throw bad;
      final okName = RegExp('^(${_folders.join('|')})/[^/\\\\]+\$');
      String? state;
      while (true) {
        final nameLen = ByteData.sublistView(await read(4)).getUint32(0);
        if (nameLen == 0 || nameLen > 2000) throw bad;
        final name = utf8.decode(await read(nameLen));
        final size = ByteData.sublistView(await read(8)).getUint64(0);
        if (name == 'END') break;
        if (size < 0 || await f.position() + size > total) throw bad;
        if (name == _stateName) {
          state = utf8.decode(await read(size));
          continue;
        }
        if (!okName.hasMatch(name) || name.endsWith('/..') || name.endsWith('/.')) throw bad;
        final out = File('$into/$name');
        out.parent.createSync(recursive: true);
        final w = await out.open(mode: FileMode.write);
        try {
          var left = size;
          while (left > 0) {
            final b = await read(left > 1048576 ? 1048576 : left);
            await w.writeFrom(b);
            left -= b.length;
          }
        } finally {
          await w.close();
        }
      }
      if (state == null) throw bad;
      return state;
    } finally {
      await f.close();
    }
  }
}
