import 'package:almentor_analytics_module/event_name_mapper.dart';
import 'package:almentor_analytics_module/events_name.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards the wire names the dashboards are built on: renaming an enum value
/// silently renames the event in Mixpanel and Braze.
void main() {
  group('convertToSnakeCase', () {
    test('sends the home floating button tap as floating_button_clicked', () {
      expect(
        EventName.floatingButtonClicked.convertToSnakeCase,
        'floating_button_clicked',
      );
    });

    test('sends the Podcasts Hub view as podcasts_hub_viewed', () {
      expect(
        EventName.podcastsHubViewed.convertToSnakeCase,
        'podcasts_hub_viewed',
      );
    });

    test('sends the guest identity step as guest_checkout_identity_submitted',
        () {
      expect(
        EventName.guestCheckoutIdentitySubmittedEvent.convertToSnakeCase,
        'guest_checkout_identity_submitted',
      );
    });

    test('sends the guest activation as guest_checkout_account_activated', () {
      expect(
        EventName.guestCheckoutAccountActivatedEvent.convertToSnakeCase,
        'guest_checkout_account_activated',
      );
    });
    test('sends the course page Download all as download_all_clicked', () {
      expect(
        EventName.downloadAllClickedEvent.convertToSnakeCase,
        'download_all_clicked',
      );
    });

    const subscriptionManagementEvents = {
      EventName.settingsMySubscriptionTappedEvent:
          'settings_my_subscription_tapped',
      EventName.subscriptionManagementViewedEvent:
          'subscription_management_viewed',
      EventName.subscriptionStoreActionTappedEvent:
          'subscription_store_action_tapped',
      EventName.subscriptionResubscribeTappedEvent:
          'subscription_resubscribe_tapped',
      EventName.subscriptionContactSupportTappedEvent:
          'subscription_contact_support_tapped',
      EventName.subscriptionLoadFailedEvent: 'subscription_load_failed',
      EventName.subscriptionRetryTappedEvent: 'subscription_retry_tapped',
    };
    subscriptionManagementEvents.forEach((event, wireName) {
      test('sends ${event.name} as $wireName', () {
        expect(event.convertToSnakeCase, wireName);
      });
    });
  });
}
