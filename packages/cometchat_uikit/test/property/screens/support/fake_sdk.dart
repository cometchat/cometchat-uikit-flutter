/// A fake CometChat SDK client for the screens that take no bloc (Pinned,
/// Saved, Search) and for whatever a bloc-driven screen still asks the SDK
/// directly (ENG-57743).
///
/// Ported from the device harness (`master_app/integration_test/device/
/// support/fake_sdk_client.dart`, ENG-57641), which `chat_uikit/test` cannot
/// import. Only the members the property screens reach are faked. Every other
/// member is recorded in [PropertySdk.unfaked] and throws, and
/// [PropertySdk.use] fails the test if anything was recorded, so a screen that
/// reaches for the real SDK fails loudly instead of going to the network.
///
/// A fetch answers from [PropertySdk.messages] / [PropertySdk.conversations],
/// which a property sets per case. [SdkPage.pending] never completes (the
/// loading state); [SdkPage.failing] throws (the error state).
library;

import 'dart:async';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
// The SDK exports none of these; they are the only seam its static API leaves.
// ignore: implementation_imports
import 'package:cometchat_sdk/src/bootstrap/sdk_registry.dart' as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/client/sdk_client.dart' as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/models/settings/settings.dart' as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/models/upload/upload_durability.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/auth/auth_repository.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/conversations/conversation_repository.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/extensions/extension_repository.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/messages/message_repository.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/settings/settings_repository.dart'
    as sdk;
// ignore: implementation_imports
import 'package:cometchat_sdk/src/domain/repositories/upload/upload_repository.dart'
    as sdk;
import 'package:flutter_test/flutter_test.dart';

import 'list_screens.dart' show kMe;

/// What one SDK fetch answers with.
class SdkPage<T> {
  /// A page holding [items].
  const SdkPage(this.items) : _mode = _Mode.items;

  /// A fetch that never completes: the screen stays loading.
  const SdkPage.pending() : items = const [], _mode = _Mode.pending;

  /// A fetch that fails: the screen shows its error state.
  const SdkPage.failing() : items = const [], _mode = _Mode.failing;

  final List<T> items;
  final _Mode _mode;

  Future<R> answer<R>(R Function(List<T> items) wrap) => switch (_mode) {
    _Mode.items => Future.sync(() => wrap(List.of(items))),
    // Never completes and schedules nothing, so no timer outlives the test.
    _Mode.pending => Completer<R>().future,
    _Mode.failing => Future.error(
      CometChatException('PROPERTY_FAILURE', 'property error state', ''),
    ),
  };
}

enum _Mode { items, pending, failing }

/// Thrown when a screen reaches an SDK member the fake does not implement.
class UnfakedSdkCall extends Error {
  UnfakedSdkCall(this.member);

  final String member;

  @override
  String toString() =>
      'UnfakedSdkCall: the property fake SDK does not fake `$member`. Fake it '
      'in test/property/screens/support/fake_sdk.dart or inject a fake bloc.';
}

String _memberName(Invocation invocation) {
  final raw = invocation.memberName.toString();
  return RegExp(r'Symbol\("(.*)"\)').firstMatch(raw)?.group(1) ?? raw;
}

Never _unfaked(String member) {
  PropertySdk.unfaked.add(member);
  throw UnfakedSdkCall(member);
}

class _Auth extends Fake implements sdk.AuthRepository {
  @override
  User? getLoggedInUser() => kMe;

  @override
  dynamic noSuchMethod(Invocation i) => _unfaked('auth.${_memberName(i)}');
}

class _Messages extends Fake implements sdk.MessageRepository {
  /// `MessagesRequest.fetchPrevious` / `fetchNext` route to one of these
  /// depending on scope. Answered through noSuchMethod so the fake does not
  /// restate the repository's named parameters.
  @override
  dynamic noSuchMethod(Invocation i) {
    final name = i.memberName;
    if (name == #getUserMessages ||
        name == #getGroupMessages ||
        name == #getMessages) {
      return PropertySdk.messages.answer(
        (m) => sdk.MessagesResult(messages: m, hasMore: false),
      );
    }
    return _unfaked('messages.${_memberName(i)}');
  }
}

class _Conversations extends Fake implements sdk.ConversationRepository {
  @override
  Future<void> markConversationAsRead(
    String conversationWithId,
    String receiverType,
  ) async {}

  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #getConversations
      ? PropertySdk.conversations.answer(
          (c) => sdk.ConversationsResult(conversations: c, hasMore: false),
        )
      : _unfaked('conversations.${_memberName(i)}');
}

/// No settings cached, as before `CometChat.init` has fetched any: feature
/// flags read during build report the SDK defaults.
class _Settings extends Fake implements sdk.SettingsRepository {
  @override
  sdk.Settings? getCachedSettings() => null;

  @override
  dynamic noSuchMethod(Invocation i) => _unfaked('settings.${_memberName(i)}');
}

/// No extension enabled, as before app settings are fetched.
class _Extensions extends Fake implements sdk.ExtensionRepository {
  @override
  Future<bool> isExtensionEnabled(String slug) async => false;

  @override
  dynamic noSuchMethod(Invocation i) =>
      _unfaked('extensions.${_memberName(i)}');
}

/// No durable upload batch, as with offline off: the composer's restore of an
/// attachment tray on open (`CometChat.getExistingUploadFileRequest`, SDK
/// 5.1.3) finds nothing to restore. Anything that would upload is un-faked.
class _Uploads extends Fake implements sdk.UploadRepository {
  @override
  sdk.UploadDurability? get durability => null;

  @override
  dynamic noSuchMethod(Invocation i) => _unfaked('uploads.${_memberName(i)}');
}

class _Client extends Fake implements sdk.SdkClient {
  @override
  final sdk.AuthRepository auth = _Auth();

  @override
  final sdk.MessageRepository messages = _Messages();

  @override
  final sdk.ConversationRepository conversations = _Conversations();

  @override
  final sdk.SettingsRepository settings = _Settings();

  @override
  final sdk.ExtensionRepository extensions = _Extensions();

  @override
  final sdk.UploadRepository uploads = _Uploads();

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation i) => _unfaked(_memberName(i));
}

abstract final class PropertySdk {
  /// What every message fetch answers with.
  static SdkPage<BaseMessage> messages = const SdkPage([]);

  /// What every conversation fetch answers with.
  static SdkPage<Conversation> conversations = const SdkPage([]);

  /// SDK members reached that the fake does not implement, in order.
  static final List<String> unfaked = [];

  static Future<void> install() async {
    messages = const SdkPage([]);
    conversations = const SdkPage([]);
    unfaked.clear();
    await sdk.SdkRegistry.clear();
    sdk.SdkRegistry.register(_Client());
  }

  static Future<void> uninstall() async {
    messages = const SdkPage([]);
    conversations = const SdkPage([]);
    await sdk.SdkRegistry.clear();
  }

  /// Registers the fake before each test of the enclosing group, and fails
  /// the test after it if a screen reached an un-faked member.
  static void use() {
    setUp(install);
    tearDown(() async {
      final reached = List.of(unfaked);
      unfaked.clear();
      await uninstall();
      expect(
        reached.toSet(),
        isEmpty,
        reason: 'the screen reached SDK members the property fake lacks',
      );
    });
  }
}
