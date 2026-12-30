// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:ffi';
import 'dart:io';

typedef _Sysctl = int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Size>, Pointer<Void>, int);
typedef _SysctlC = Int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Size>, Pointer<Void>, Size);
typedef _Property = int Function(Pointer<Uint8>, Pointer<Uint8>);
typedef _PropertyC = Int Function(Pointer<Uint8>, Pointer<Uint8>);

/// Model, system and memory straight from the system, without a plugin.
({String? model, String? system, int? memory}) readDevice() {
  try {
    if (Platform.isIOS || Platform.isMacOS) return _apple();
    if (Platform.isAndroid) return _android();
    if (Platform.isLinux) {
      return (
        model: File('/sys/class/dmi/id/product_name').readAsStringSync().trim(),
        system: Platform.operatingSystemVersion,
        memory: null,
      );
    }
  } on Object {
    // Better a report without the model than none.
  }
  return (model: null, system: Platform.operatingSystemVersion, memory: null);
}

({String? model, String? system, int? memory}) _apple() {
  final libc = DynamicLibrary.process(), sysctl = libc.lookupFunction<_SysctlC, _Sysctl>('sysctlbyname');
  final number = RegExp(r'\d+(\.\d+)*').firstMatch(Platform.operatingSystemVersion)?[0];
  final model =
      Platform.environment['SIMULATOR_MODEL_IDENTIFIER'] ??
      _with(libc, Platform.isIOS ? 'hw.machine' : 'hw.model', (key, out) {
        final length = out.cast<Size>()..value = 200;
        final text = out + 16;
        return sysctl(key, text, length, nullptr, 0) == 0 ? _text(text, length.value) : null;
      });
  final memory = _with(libc, 'hw.memsize', (key, out) {
    final length = out.cast<Size>()..value = 8;
    final bytes = (out + 16).cast<Uint64>();
    return sysctl(key, bytes.cast(), length, nullptr, 0) == 0 ? bytes.value : null;
  });
  final name = switch (model) {
    _ when Platform.isMacOS => 'macOS',
    final m? when m.startsWith('iPad') => 'iPadOS',
    final m? when m.startsWith('AppleTV') => 'tvOS',
    _ => 'iOS',
  };
  return (model: model, system: '$name $number', memory: memory);
}

({String? model, String? system, int? memory}) _android() {
  final libc = DynamicLibrary.open('libc.so');
  final property = libc.lookupFunction<_PropertyC, _Property>('__system_property_get');
  // A property is at most 92 bytes long.
  String? get(String key) => _with(libc, key, (name, out) {
    final length = property(name, out);
    return length > 0 ? _text(out, length) : null;
  });
  final maker = get('ro.product.manufacturer'), model = get('ro.product.model');
  return (
    model: [?maker, ?model].join(' '),
    system: 'Android ${get('ro.build.version.release')} (API ${get('ro.build.version.sdk')})',
    memory: null,
  );
}

String _text(Pointer<Uint8> at, int length) =>
    String.fromCharCodes(at.asTypedList(length.clamp(0, 200)).takeWhile((c) => c != 0));

/// Lends 256 bytes for the answer and [key] as a C string.
T _with<T>(DynamicLibrary libc, String key, T Function(Pointer<Uint8> key, Pointer<Uint8> out) ask) {
  final malloc = libc.lookupFunction<Pointer<Uint8> Function(Size), Pointer<Uint8> Function(int)>('malloc');
  final free = libc.lookupFunction<Void Function(Pointer<Uint8>), void Function(Pointer<Uint8>)>('free');
  final all = malloc(256 + key.length + 1);
  try {
    all.asTypedList(256 + key.length + 1)
      ..fillRange(0, 256 + key.length + 1, 0)
      ..setAll(256, key.codeUnits);
    return ask(all + 256, all);
  } finally {
    free(all);
  }
}
