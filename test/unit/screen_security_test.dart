import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/core/platform/screen_security_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel(
    MethodChannelScreenSecurity.channelName,
  );
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late MethodChannelScreenSecurity security;

  void handleCalls(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(() {
    calls = <MethodCall>[];
    security = MethodChannelScreenSecurity();
    handleCalls((MethodCall call) async => null);
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('uses the channel served by MainActivity', () {
    expect(
      MethodChannelScreenSecurity.channelName,
      'com.tessera.authenticator/security',
    );
  });

  test('starts with no applied value', () {
    expect(security.appliedValue, isNull);
  });

  test('enables protection with the exact method and argument map', () async {
    await security.setSecure(true);

    expect(calls, hasLength(1));
    expect(calls.single.method, 'setSecure');
    expect(calls.single.arguments, <Object?, Object?>{'enabled': true});
    expect(security.appliedValue, isTrue);
  });

  test('disables protection with the exact method and argument map', () async {
    await security.setSecure(true);
    await security.setSecure(false);

    expect(calls, hasLength(2));
    expect(calls.first.method, 'setSecure');
    expect(calls.first.arguments, <Object?, Object?>{'enabled': true});
    expect(calls.last.method, 'setSecure');
    expect(calls.last.arguments, <Object?, Object?>{'enabled': false});
    expect(security.appliedValue, isFalse);
  });

  test('records the last successfully applied value', () async {
    await security.setSecure(false);

    expect(security.appliedValue, isFalse);
  });

  test('tolerates a missing plugin and forgets the applied value', () async {
    await security.setSecure(true);
    expect(security.appliedValue, isTrue);

    handleCalls((MethodCall call) async {
      throw MissingPluginException('no host implementation');
    });

    await expectLater(security.setSecure(false), completes);
    expect(security.appliedValue, isNull);
    expect(calls.last.method, 'setSecure');
  });

  test(
    'tolerates a platform exception and forgets the applied value',
    () async {
      await security.setSecure(true);
      expect(security.appliedValue, isTrue);

      handleCalls((MethodCall call) async {
        throw PlatformException(code: 'window_unavailable');
      });

      await expectLater(security.setSecure(false), completes);
      expect(security.appliedValue, isNull);
    },
  );

  test('a failed call never applies the requested value', () async {
    handleCalls((MethodCall call) async {
      throw PlatformException(code: 'window_unavailable');
    });

    await expectLater(security.setSecure(true), completes);
    expect(security.appliedValue, isNull);
  });
}
