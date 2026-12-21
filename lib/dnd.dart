import 'package:flutter/services.dart';

/// «عدم الإزعاج» وقت الجلسة: بيسكّت الرسايل والمكالمات (المنبه بس اللي بيرن)، وبيرجّع الوضع زي ما كان.
class Dnd {
  static const _ch = MethodChannel('rakkez/dnd');

  static Future<bool> allowed() async {
    try {
      return await _ch.invokeMethod<bool>('allowed') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings() async {
    try {
      await _ch.invokeMethod('openSettings');
    } catch (_) {}
  }

  // عدد الجلسات المفتوحة (لما «كمّل مذاكرة» تفتح جلسة جديدة قبل ما القديمة تقفل)
  static int _active = 0;

  static Future<bool> on() async {
    _active++;
    try {
      return await _ch.invokeMethod<bool>('on') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// بيرجّع الوضع القديم لما آخر جلسة تقفل.
  static Future<void> off() async {
    if (_active > 0) _active--;
    if (_active > 0) return;
    await reset();
  }

  /// بيرجّع الوضع القديم على طول (أول ما التطبيق يفتح). آمن لو مفيش حاجة اتشغلت.
  static Future<void> reset() async {
    try {
      await _ch.invokeMethod('off');
    } catch (_) {}
  }
}
