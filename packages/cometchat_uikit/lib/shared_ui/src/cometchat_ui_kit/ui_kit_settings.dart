import '../../../shared_ui/cometchat_uikit_shared.dart';
import '../../../call_ui/src/call_settings/cometchat_call_push_bridge.dart';
import '../../../call_ui/src/calling_configuration.dart';

///Used to set Ui kit level settings
class UIKitSettings {
  final String? appId;
  final String? region;
  final String? subscriptionType;
  final bool? autoEstablishSocketConnection;
  final String? authKey;

  ///[enableCalls] when true, initializes the CometChat Calls SDK
  ///and registers the calling extension (call buttons, incoming/outgoing call screens, call message templates).
  ///Defaults to false.
  ///
  ///The UI Kit then also starts its call handling (the incoming call
  ///listener, the Calls SDK login) at login and stops it at logout.
  ///`CometChatUIKit.init`, `login` and `loginWithAuthToken` call their
  ///onSuccess, and complete their futures, once the Calls SDK is set up:
  ///within about 22 s (10 s for an init that restores no session). A Calls
  ///SDK failure never turns into onError. Await them behind a splash screen,
  ///not before `runApp`.
  final bool enableCalls;

  ///[callingConfiguration] optional configuration for call buttons, incoming call, outgoing call, and group call settings.
  ///
  ///The incoming call banner and the meeting bubble read it whether or not
  ///[enableCalls] is set; the message header's call buttons, which only
  ///appear with [enableCalls], read it too. It wins over the configuration
  ///passed to the deprecated `CallEventService.init(configuration:)`.
  final CallingConfiguration? callingConfiguration;

  ///[callPushBridge] the push ringer incoming calls ring through (ringing
  ///v2): the UI Kit joins the calls answered on its ring screen, answers
  ///and declines through it, and reports its calls to CallKit on iOS. See
  ///[CometChatCallPushBridge]. Needed for calls to ring on Android and iOS;
  ///not used on web.
  final CometChatCallPushBridge? callPushBridge;

  ///[enableThreadSubscription] feature gate for the thread follow/unfollow
  ///surfaces (the message action-sheet option and the threaded-header
  ///control). Defaults to false: with the gate off neither surface renders
  ///and no thread-subscription request is made, regardless of the individual
  ///visibility flags. There is no server-side capability signal, so this
  ///opt-in is the only control.
  final bool enableThreadSubscription;

  ///[layoutDirection] the direction every UI Kit component lays out in,
  ///unless a component sets its own. Defaults to
  ///[CometChatLayoutDirection.auto], which follows the app's own direction,
  ///so apps that don't set it see no change. Change it after init with
  ///`CometChatUIKit.setLayoutDirection`, which applies to components
  ///created afterwards.
  ///
  ///The UI Kit never changes the app's own direction or locale: with `rtl`
  ///the kit's components are right to left and the app's screens stay as they
  ///are. Language is a separate setting, made through the app's locale.
  final CometChatLayoutDirection layoutDirection;

  final String? adminHost;
  final String? clientHost;
  final List<String>? roles;
  final DateTimeFormatterCallback? dateTimeFormatterCallback;

  ///[offlineConfig] optional offline-support configuration, passed straight
  ///through to the SDK's `AppSettings`. Never read back by the kit. When
  ///absent, offline support is off and the kit behaves exactly as today.
  final OfflineConfig? offlineConfig;

  UIKitSettings._builder(UIKitSettingsBuilder builder)
    : appId = builder.appId,
      region = builder.region,
      subscriptionType = builder.subscriptionType,
      autoEstablishSocketConnection =
          builder.autoEstablishSocketConnection ?? true,
      authKey = builder.authKey,
      enableCalls = builder.enableCalls,
      callingConfiguration = builder.callingConfiguration,
      callPushBridge = builder.callPushBridge,
      enableThreadSubscription = builder.enableThreadSubscription,
      layoutDirection = builder.layoutDirection,
      adminHost = builder.adminHost,
      clientHost = builder.clientHost,
      roles = builder.roles,
      dateTimeFormatterCallback = builder.dateTimeFormatterCallback,
      offlineConfig = builder.offlineConfig;
}

///Builder class for [UIKitSettings]
class UIKitSettingsBuilder {
  String? appId;
  String? region;
  String? subscriptionType;
  List<String>? roles;
  bool? autoEstablishSocketConnection;
  String? authKey;

  ///[enableCalls] when true, initializes the CometChat Calls SDK
  ///and registers the calling extension. Defaults to false.
  ///See [UIKitSettings.enableCalls] for when onSuccess is called with it.
  bool enableCalls = false;

  ///[callingConfiguration] optional configuration for call buttons, incoming call, outgoing call, and group call settings.
  ///See [UIKitSettings.callingConfiguration] for where it is read.
  CallingConfiguration? callingConfiguration;

  ///[callPushBridge] the push ringer incoming calls ring through (ringing
  ///v2). See [UIKitSettings.callPushBridge].
  CometChatCallPushBridge? callPushBridge;

  ///[enableThreadSubscription] feature gate for the thread follow/unfollow
  ///surfaces. Defaults to false (both surfaces stay hidden).
  bool enableThreadSubscription = false;

  ///[layoutDirection] the direction every UI Kit component lays out in:
  ///`auto` (default, follow the app), `ltr` or `rtl`. See
  ///[UIKitSettings.layoutDirection].
  CometChatLayoutDirection layoutDirection = CometChatLayoutDirection.auto;

  String? adminHost;
  String? clientHost;
  DateTimeFormatterCallback? dateTimeFormatterCallback;

  ///[offlineConfig] optional offline-support configuration, passed straight
  ///through to the SDK's `AppSettings`. Absent ⇒ offline off.
  ///See [UIKitSettings.offlineConfig].
  OfflineConfig? offlineConfig;

  UIKitSettingsBuilder();

  UIKitSettings build() {
    return UIKitSettings._builder(this);
  }
}
