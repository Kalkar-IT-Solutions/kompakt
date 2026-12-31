// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

typedef _Sysctl = int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Size>, Pointer<Void>, int);
typedef _SysctlC = Int Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Size>, Pointer<Void>, Size);
typedef _Name = Pointer<Void> Function(Pointer<Uint8>);
typedef _Send = Pointer<Void> Function(Pointer<Void>, Pointer<Void>);
typedef _Count = int Function(Pointer<Void>, Pointer<Void>);
typedef _CountC = Size Function(Pointer<Void>, Pointer<Void>);
typedef _At = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, int);
typedef _AtC = Pointer<Void> Function(Pointer<Void>, Pointer<Void>, Size);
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

/// MetricKit starts to collect once an app has asked for its manager.
void watchCrashes() {
  try {
    _metrics((_, _) {});
  } on Object {
    // Then there are no reports.
  }
}

/// The last five reports of MetricKit about crashes and hangs, straight from the system, without a plugin.
List<Object?>? readCrashes() => _metrics((manager, objc) {
  final payloads = objc.send(manager, 'pastDiagnosticPayloads');
  final count = objc.count(payloads, 'count');
  return [
    for (var i = count > 5 ? count - 5 : 0; i < count; i++)
      if (objc.send(objc.at(payloads, 'objectAtIndex:', i), 'JSONRepresentation') case final data when data != nullptr)
        jsonDecode(utf8.decode(objc.send(data, 'bytes').cast<Uint8>().asTypedList(objc.count(data, 'length')))),
  ];
});

T? _metrics<T>(T Function(Pointer<Void> manager, _ObjC objc) ask) {
  DynamicLibrary.open('/System/Library/Frameworks/MetricKit.framework/MetricKit');
  final objc = _ObjC(DynamicLibrary.process());
  final pool = objc.push();
  try {
    final manager = objc.send(objc.type('MXMetricManager'), 'sharedManager');
    return manager == nullptr ? null : ask(manager, objc);
  } finally {
    objc.pop(pool);
  }
}

typedef _Notice = Void Function(Pointer<Void>, Pointer<Void>, Pointer<Void>, Pointer<Void>, Pointer<Void>);
typedef _AddC = Void Function(
  Pointer<Void>,
  Pointer<Void>,
  Pointer<NativeFunction<_Notice>>,
  Pointer<Void>,
  Pointer<Void>,
  Long,
);
typedef _Add = void Function(
  Pointer<Void>,
  Pointer<Void>,
  Pointer<NativeFunction<_Notice>>,
  Pointer<Void>,
  Pointer<Void>,
  int,
);
NativeCallable<_Notice>? _shots;

/// iPhone and iPad call [taken] after a screenshot, straight from the system, without a plugin. False if they do not.
bool watchScreenshots(void Function() taken) {
  if (!Platform.isIOS) return false;
  if (_shots != null) return true;
  try {
    final lib = DynamicLibrary.process();
    final name = lib.lookup<Pointer<Void>>('UIApplicationUserDidTakeScreenshotNotification').value;
    final center = lib.lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
      'CFNotificationCenterGetLocalCenter',
    )();
    final add = lib.lookupFunction<_AddC, _Add>('CFNotificationCenterAddObserver');
    // Kept for as long as the app runs; the notice comes back on the thread of Dart.
    final shots = NativeCallable<_Notice>.listener(
      (Pointer<Void> _, Pointer<Void> _, Pointer<Void> _, Pointer<Void> _, Pointer<Void> _) => taken(),
    )..keepIsolateAlive = false;
    const immediately = 4;
    add(center, shots.nativeFunction.cast(), shots.nativeFunction, name, nullptr, immediately);
    _shots = shots;
    return true;
  } on Object {
    return false;
  }
}

/// Just enough of the Objective-C runtime to ask an object for something. A message to nil gives nil, as there.
class _ObjC {
  _ObjC(this._lib);
  final DynamicLibrary _lib;

  late final push = _lib.lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>('objc_autoreleasePoolPush');
  late final pop = _lib.lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
    'objc_autoreleasePoolPop',
  );
  late final _class = _lib.lookupFunction<_Name, _Name>('objc_getClass');
  late final _selector = _lib.lookupFunction<_Name, _Name>('sel_registerName');
  late final _send = _lib.lookupFunction<_Send, _Send>('objc_msgSend');
  late final _count = _lib.lookupFunction<_CountC, _Count>('objc_msgSend');
  late final _at = _lib.lookupFunction<_AtC, _At>('objc_msgSend');

  Pointer<Void> type(String name) => _with(_lib, name, (key, _) => _class(key));
  Pointer<Void> _sel(String name) => _with(_lib, name, (key, _) => _selector(key));
  Pointer<Void> send(Pointer<Void> to, String what) => _send(to, _sel(what));
  int count(Pointer<Void> to, String what) => _count(to, _sel(what));
  Pointer<Void> at(Pointer<Void> to, String what, int index) => _at(to, _sel(what), index);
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
