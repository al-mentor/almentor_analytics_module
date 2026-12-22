import 'package:almentor_analytics_module/analytics_sdks/braze/braze_sdk.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _brazeChannel = MethodChannel('braze_plugin');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(_brazeChannel, (call) async {
      calls.add(call);
      return null;
    });
    BrazeSdk.initBraze();
    calls.clear();
  });

  tearDown(() => messenger.setMockMethodCallHandler(_brazeChannel, null));

  for (final code in ['ar', 'en']) {
    test('setAppLanguage($code) sets language and user_lang to $code', () {
      BrazeSdk.setAppLanguage(code);

      expect(calls.map((c) => [c.method, c.arguments]), [
        [
          'setLanguage',
          {'language': code}
        ],
        [
          'setStringCustomUserAttribute',
          {'key': 'user_lang', 'value': code}
        ],
      ]);
    });
  }

  test('requestImmediateDataFlush flushes', () {
    BrazeSdk.requestImmediateDataFlush();

    expect(calls.single.method, 'requestImmediateDataFlush');
  });

  test('requestBannersRefresh requests the given placements', () {
    BrazeSdk.requestBannersRefresh(['global_top_ribbon']);

    expect(calls.single.method, 'requestBannersRefresh');
    expect(calls.single.arguments, {
      'placementIds': ['global_top_ribbon'],
    });
  });
}
