import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'theme.dart';

/// يصوّر صورة أو يختارها من المعرض، ويحفظ نسخة جوه التطبيق. بيرجع مسارها.
Future<String?> pickCardPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera, color: kPrimary),
            title: const Text('صوّر دلوقتي'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: kPrimary),
            title: const Text('اختار من المعرض'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final x = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
    if (x == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final d = Directory('${dir.path}/card_images');
    if (!d.existsSync()) d.createSync(recursive: true);
    final dest = '${d.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(x.path).copy(dest);
    return dest;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('مقدرتش أجيب الصورة: $e')));
    }
    return null;
  }
}

/// صورة البطاقة. لو دوست عليها بتفتح كبيرة وتقدر تكبّرها بصباعين.
class PhotoView extends StatelessWidget {
  final String path;
  final double? height;
  const PhotoView(this.path, {super.key, this.height});

  @override
  Widget build(BuildContext context) {
    final f = File(path);
    if (!f.existsSync()) {
      return const Text('الصورة مش موجودة', style: TextStyle(color: kMuted, fontSize: 12));
    }
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.file(f)),
          ),
        ),
      )),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          f,
          height: height,
          width: double.infinity,
          fit: height == null ? BoxFit.fitWidth : BoxFit.cover,
          alignment: Alignment.topCenter,
        ),
      ),
    );
  }
}
