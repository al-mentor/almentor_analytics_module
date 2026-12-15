import 'dart:async';

import 'package:almentor_analytics_module/analytics_sdks/user_data.dart';
import 'package:almentor_analytics_module/event_name_mapper.dart';
import 'package:almentor_analytics_module/events_name.dart';
import 'package:braze_plugin/braze_plugin.dart';

// Braze Banners: the app renders placements with this view, so braze_plugin
// stays a dependency of this package only.
export 'package:braze_plugin/braze_plugin.dart'
    show BrazeBannerView, BrazeBannerDismissEvent;

class BrazeSdk {
  const BrazeSdk._();

  static BrazePlugin? _braze;

  static BrazePlugin? get braze => _braze;

  static void initBraze() {
    _braze = BrazePlugin(
      customConfigs: {replayCallbacksConfigKey: true},
    );
    _braze!.enableSDK();
  }

  /// Fetches Braze Banners for [placementIds]. Banners are never fetched
  /// until this runs once; after that Braze refreshes them on each new
  /// session and on changeUser. Each call spends one of the SDK's refresh
  /// tokens (5 per session, 1 back every 180 s).
  static void requestBannersRefresh(List<String> placementIds) {
    _braze?.requestBannersRefresh(placementIds);
  }

  /// Writes the language the user picked in the app ('ar' | 'en') to both
  /// Braze's standard language field and the `user_lang` custom attribute,
  /// so messages can personalise on either.
  static void setAppLanguage(String languageCode) {
    _braze?.setLanguage(languageCode);
    _braze?.setStringCustomUserAttribute('user_lang', languageCode);
  }

  /// Sends queued data (e.g. a language change) to Braze now, so a banner
  /// refresh right after it renders with the new values.
  static void requestImmediateDataFlush() {
    _braze?.requestImmediateDataFlush();
  }

  static void logUser(UserData userData) {
    if (_braze == null) {
      initBraze();
    }
    if (userData.userId == null || userData.userId!.isEmpty) {
      return;
    }
    _braze!.changeUser(userData.userId!);
    if (userData.userName != null) {
      _braze!.setFirstName(userData.userName!);
    }
    if (userData.phoneNumber != null) {
      _braze!.setPhoneNumber(userData.phoneNumber!);
    }
    if (userData.email != null) {
      _braze!.setEmail(userData.email!);
    }
    if (userData.language != null) {
      _braze!.setLanguage(userData.language!);
    }
    if (userData.isSubscribed != null) {
      _braze!.setStringCustomUserAttribute(
        'is_subscribed',
        userData.isSubscribed! ? 'Yes' : 'No',
      );
    }
    if (userData.userType != null) {
      _braze!.setStringCustomUserAttribute(
        'user_type',
        userData.userType ?? "",
      );
    }
    if (userData.firstSubscriptionDate != null) {
      _braze!.setStringCustomUserAttribute(
        'first_subscription_date',
        userData.firstSubscriptionDate!,
      );
    }
    if (userData.signUpDate != null) {
      _braze!.setStringCustomUserAttribute(
        'sign_up_date',
        userData.signUpDate!,
      );
    }
  }

  static void reset() {}

  static StreamSubscription<BrazeInAppMessage>? listenToInAppMessages(
    void Function(BrazeInAppMessage message) onMessage,
  ) {
    return _braze?.subscribeToInAppMessages(onMessage)
        as StreamSubscription<BrazeInAppMessage>?;
  }

  static void logBrazeEvent(
    EventName eventName,
    dynamic eventValue,
  ) async {
    braze!.logCustomEvent(
      eventName.convertToSnakeCase,
      properties: eventValue,
    );
  }
}
