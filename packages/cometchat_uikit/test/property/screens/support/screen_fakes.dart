/// Repository-backed fake blocs for the ENG-57743 list screens (AI Chat
/// History, Notification Feed), and the message generators the message-based
/// screens are fed.
///
/// Each bloc is the screen's real public bloc over a fake repository, handed
/// in through the constructor seam the bloc already has, with SDK listeners
/// off. Ported from the device harness (`master_app/integration_test/device/
/// support/fake_blocs.dart`, ENG-57649), which `chat_uikit/test`
/// cannot import. A repository answers with a [RepoPage]: a page, a page
/// that never comes (the loading state), or a failure (the error state).
library;

import 'dart:async';
import 'dart:math';

// The barrel hides these: their names clash with other screens' use cases.
import 'package:cometchat_chat_uikit/chat_ui/src/ai_assistant_chat_history/domain/domain.dart'
    as ai_history
    show GetLoggedInUserUseCase;
import 'package:cometchat_chat_uikit/chat_ui/src/notification_feed/domain/domain.dart'
    as feed
    show GetUnreadCountUseCase;
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

import 'list_screens.dart';

// ---------------------------------------------------------------------------
// What a fake repository answers with
// ---------------------------------------------------------------------------

/// One page a fake repository serves.
class RepoPage<T> {
  const RepoPage(this.items) : _mode = 0;

  /// Never answers: the screen stays in its loading state.
  const RepoPage.pending() : items = const [], _mode = 1;

  /// Answers with a failure: the screen shows its error state.
  const RepoPage.failing() : items = const [], _mode = 2;

  final List<T> items;
  final int _mode;

  Future<Result<List<T>>> answer() => switch (_mode) {
    0 => Future.value(Success(List.of(items))),
    // Never completes and schedules nothing, so no timer outlives the test.
    1 => Completer<Result<List<T>>>().future,
    _ => Future.value(
      Failure(message: 'property error state', code: 'PROPERTY_FAILURE'),
    ),
  };
}

// ---------------------------------------------------------------------------
// Message generators (ENG-57743 AC1)
// ---------------------------------------------------------------------------

/// The peer of every generated one-to-one conversation.
final User kPeer = User(uid: 'property-peer', name: 'Peer');

/// The group of every generated group conversation.
final Group kGroup = Group(
  guid: 'property-group',
  name: 'Property group',
  type: GroupTypeConstants.public,
  membersCount: 12,
  hasJoined: true,
);

/// Fixed so every run of a seed renders the same dates.
final DateTime _base = DateTime.utc(2026, 11, 3, 9, 41);

/// Message text: [genDisplayName]'s mix of Latin, Arabic, emoji and long
/// unbroken words, 0 to 200 UTF-16 units.
String genMessageText(Random r) => genDisplayName(r);

/// The kinds of message the generators make.
enum MessageKind { text, image, file, poll, deleted }

/// Message [i] of a generated conversation with [kPeer] (or [kGroup] when
/// [group]): any [MessageKind], from either side, with 0 to 50 thread
/// replies, and, when outgoing, any receipt state.
BaseMessage genMessage(Random r, int i, {bool group = false}) {
  final outgoing = r.nextBool();
  final sender = outgoing
      ? kMe
      : (group ? User(uid: 'm$i', name: genDisplayName(r)) : kPeer);
  final AppEntity receiver = group ? kGroup : (outgoing ? kPeer : kMe);
  final receiverUid = group ? kGroup.guid : (outgoing ? kPeer.uid : kMe.uid);
  final receiverType = group
      ? ReceiverTypeConstants.group
      : ReceiverTypeConstants.user;
  final conversationId = group
      ? 'group_${kGroup.guid}'
      : '${kPeer.uid}_user_${kMe.uid}';
  final sentAt = _base.add(Duration(minutes: i * 7));
  final replies = r.chance(0.3) ? r.between(0, 50) : 0;
  // A receipt state for an outgoing message: sent, delivered or read.
  final receipt = outgoing ? r.nextInt(3) : 0;
  final deliveredAt = receipt >= 1
      ? sentAt.add(const Duration(minutes: 1))
      : null;
  final readAt = receipt >= 2 ? sentAt.add(const Duration(minutes: 2)) : null;

  final kind = r.pick(MessageKind.values);
  final id = 1000 + i;
  switch (kind) {
    case MessageKind.text:
    case MessageKind.deleted:
      final deleted = kind == MessageKind.deleted;
      return TextMessage(
        id: id,
        text: deleted ? '' : genMessageText(r),
        sender: sender,
        receiver: receiver,
        receiverUid: receiverUid,
        receiverType: receiverType,
        type: MessageTypeConstants.text,
        category: MessageCategoryConstants.message,
        conversationId: conversationId,
        sentAt: sentAt,
        replyCount: replies,
        deliveredAt: deliveredAt,
        readAt: readAt,
        deletedAt: deleted ? sentAt.add(const Duration(minutes: 3)) : null,
        deletedBy: deleted ? sender.uid : null,
      );
    case MessageKind.image:
    case MessageKind.file:
      final image = kind == MessageKind.image;
      final name = '${genAlnum(r, min: 1, max: 60)}.${image ? 'png' : 'pdf'}';
      return MediaMessage(
        id: id,
        sender: sender,
        receiver: receiver,
        receiverUid: receiverUid,
        receiverType: receiverType,
        type: image ? MessageTypeConstants.image : MessageTypeConstants.file,
        category: MessageCategoryConstants.message,
        conversationId: conversationId,
        sentAt: sentAt,
        replyCount: replies,
        deliveredAt: deliveredAt,
        readAt: readAt,
        caption: r.chance(0.5) ? genMessageText(r) : null,
        // Never fetched: images go through mockNetworkImagesFor, a file
        // downloads only on tap. The host is reserved (.invalid).
        attachment: Attachment(
          'https://property-test.invalid/$name',
          name,
          image ? 'png' : 'pdf',
          image ? 'image/png' : 'application/pdf',
          r.between(1, 50 * 1024 * 1024),
        ),
      );
    case MessageKind.poll:
      final n = r.between(2, 5);
      final options = {for (var o = 1; o <= n; o++) '$o': genMessageText(r)};
      final counts = {for (final k in options.keys) k: r.between(0, 20)};
      return CustomMessage(
        id: id,
        sender: sender,
        receiver: receiver,
        receiverUid: receiverUid,
        receiverType: receiverType,
        type: ExtensionType.extensionPoll,
        category: MessageCategoryConstants.custom,
        conversationId: conversationId,
        sentAt: sentAt,
        replyCount: replies,
        deliveredAt: deliveredAt,
        readAt: readAt,
        customData: {'question': genMessageText(r), 'options': options},
        metadata: {
          '@injected': {
            'extensions': {
              'polls': {
                'id': 'property-poll-$id',
                'options': {
                  for (final e in options.entries)
                    e.key: {
                      'text': e.value,
                      'count': counts[e.key],
                      'voters': <String, dynamic>{},
                    },
                },
                'total': counts.values.fold<int>(0, (a, b) => a + b),
              },
            },
          },
        },
      );
  }
}

/// Whether [m] was sent by the logged-in user.
bool isOutgoing(BaseMessage m) => m.sender?.uid == kMe.uid;

/// One line about [m], for a failure report.
String describeMessage(BaseMessage m) {
  final side = isOutgoing(m) ? 'out' : 'in';
  final body = switch (m) {
    final TextMessage t when t.deletedAt != null => 'deleted',
    final TextMessage t => 'text ${show(t.text)}',
    final MediaMessage mm => '${mm.type} ${show(mm.attachment?.fileName)}',
    final CustomMessage c => 'poll ${show(c.customData?['question'])}',
    _ => m.type,
  };
  return '#${m.id} $side $body, ${m.replyCount} replies';
}

// ---------------------------------------------------------------------------
// AI assistant chat history
// ---------------------------------------------------------------------------

class _FakeAIHistoryRepository implements AIAssistantChatHistoryRepository {
  _FakeAIHistoryRepository(this.page);

  final RepoPage<BaseMessage> page;
  bool _served = false;

  @override
  Future<Result<List<BaseMessage>>> fetchMessages(MessagesRequest request) {
    // One page, then an empty one: the bloc reads an empty page as the end.
    if (_served) return Future.value(const Success(<BaseMessage>[]));
    _served = true;
    return page.answer();
  }

  @override
  Future<Result<BaseMessage>> deleteMessage(int messageId) async =>
      Failure(message: 'deleting is not faked', code: 'NOT_FAKED');

  @override
  Future<Result<User?>> getLoggedInUser() async => Success(kMe);

  @override
  Future<Result<Conversation?>> getConversation(
    String conversationWith,
    String conversationType,
  ) async => const Success(null);
}

/// [AIAssistantChatHistoryBloc] for [user], fed [page]. The screen loads
/// only a bloc it built itself, so this one starts its own first load.
class FakeAIAssistantChatHistoryBloc extends AIAssistantChatHistoryBloc {
  FakeAIAssistantChatHistoryBloc(
    RepoPage<BaseMessage> page, {
    required User user,
  }) : this._(_FakeAIHistoryRepository(page), user);

  FakeAIAssistantChatHistoryBloc._(
    _FakeAIHistoryRepository repository,
    User user,
  ) : super(
        fetchChatHistoryUseCase: FetchChatHistoryUseCase(repository),
        deleteChatHistoryMessageUseCase: DeleteChatHistoryMessageUseCase(
          repository,
        ),
        getLoggedInUserUseCase: ai_history.GetLoggedInUserUseCase(repository),
        user: user,
      ) {
    add(const LoadChatHistory());
  }
}

// ---------------------------------------------------------------------------
// Notification feed
// ---------------------------------------------------------------------------

class _FakeFeedRepository implements NotificationFeedRepository {
  _FakeFeedRepository(this.page, this.categories);

  final RepoPage<NotificationFeedItem> page;
  final List<NotificationCategory> categories;
  bool _served = false;

  @override
  Future<Result<List<NotificationFeedItem>>> fetchFeedItems(
    NotificationFeedRequest request,
  ) {
    if (_served) return Future.value(const Success(<NotificationFeedItem>[]));
    _served = true;
    return page.answer();
  }

  @override
  Future<Result<List<NotificationCategory>>> fetchCategories(
    NotificationCategoriesRequest request,
  ) async => Success(List.of(categories));

  @override
  Future<Result<void>> markAsDelivered(NotificationFeedItem feedItem) async =>
      const Success(null);

  @override
  Future<Result<void>> markAsRead(NotificationFeedItem feedItem) async =>
      const Success(null);

  @override
  Future<Result<void>> reportEngagement(
    NotificationFeedItem feedItem,
    String interactionString,
  ) async => const Success(null);

  @override
  Future<Result<int>> getUnreadCount() async =>
      Success(page.items.where((i) => i.readAt == null).length);

  @override
  Future<Result<NotificationFeedItem>> getItem(String id) async =>
      Failure(message: 'no item $id', code: 'NOT_FOUND');
}

/// [NotificationFeedBloc] fed [page] under [categories], SDK listeners off.
/// It starts its own first load, as the real one does. Close it (see
/// [ownBloc]): it polls the unread count on a timer.
class FakeNotificationFeedBloc extends NotificationFeedBloc {
  FakeNotificationFeedBloc(
    RepoPage<NotificationFeedItem> page, {
    List<NotificationCategory> categories = const [],
  }) : this._(_FakeFeedRepository(page, categories));

  FakeNotificationFeedBloc._(_FakeFeedRepository repository)
    : super(
        getFeedItemsUseCase: GetFeedItemsUseCase(repository),
        getCategoriesUseCase: GetCategoriesUseCase(repository),
        markFeedDeliveredUseCase: MarkFeedDeliveredUseCase(repository),
        markFeedReadUseCase: MarkFeedReadUseCase(repository),
        reportFeedEngagementUseCase: ReportFeedEngagementUseCase(repository),
        getUnreadCountUseCase: feed.GetUnreadCountUseCase(repository),
        getFeedItemUseCase: GetFeedItemUseCase(repository),
        disableSDKListeners: true,
      );
}
