/// Repository-backed fakes for the ENG-57743 message screens (Message List,
/// Message Composer, Message Information), and the receipt generator the
/// information sheet is fed.
///
/// Each bloc is the screen's real public bloc over a fake repository, handed
/// in through the constructor seam the bloc already has, with SDK listeners
/// off. Ported from the device harness (`master_app/integration_test/device/
/// support/fake_blocs.dart`, ENG-57643 and ENG-57647), which `chat_uikit/test`
/// cannot import. A repository answers with a [RepoPage]: a page, a page that
/// never comes (the loading state), or a failure (the error state).
library;

import 'dart:math';

// The barrel hides these: their names clash with other screens' use cases.
import 'package:cometchat_chat_uikit/chat_ui/src/message_list/domain/domain.dart'
    as message_list
    show GetLoggedInUserUseCase, MarkAsDeliveredUseCase;
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'list_screens.dart';
import 'screen_fakes.dart';

// ---------------------------------------------------------------------------
// Message list
// ---------------------------------------------------------------------------

class _FakeMessageListRepository implements MessageListRepository {
  _FakeMessageListRepository(this.page);

  final RepoPage<BaseMessage> page;

  @override
  Future<Result<List<BaseMessage>>> getMessages({
    required String conversationWith,
    required String conversationType,
    int limit = 30,
    int? parentMessageId,
    List<String>? types,
    List<String>? categories,
    bool hideReplies = true,
    bool withParent = true,
  }) => page.answer();

  /// One page only: there is nothing older or newer than it.
  @override
  Future<Result<List<BaseMessage>>> fetchPreviousMessages({
    required MessagesRequest request,
  }) async => const Success(<BaseMessage>[]);

  @override
  Future<Result<List<BaseMessage>>> fetchNextMessages({
    required MessagesRequest request,
  }) async => const Success(<BaseMessage>[]);

  @override
  Future<Result<void>> markAsRead(BaseMessage message) async =>
      const Success(null);

  @override
  Future<Result<void>> markAsDelivered(BaseMessage message) async =>
      const Success(null);

  @override
  Future<Result<User?>> getLoggedInUser() async => Success(kMe);

  @override
  Future<Result<Conversation>> getConversation({
    required String conversationWith,
    required String conversationType,
  }) async => Failure(message: 'no conversation is faked', code: 'NOT_FOUND');

  @override
  Future<Result<Conversation>> markMessageAsUnread(BaseMessage message) async =>
      Failure(message: 'mark as unread is not faked', code: 'NOT_FAKED');
}

/// [MessageListBloc] for [user] or [group], fed [page], SDK listeners off.
/// The list loads an injected bloc itself. Close it (see [ownBloc]): the
/// list leaves an injected bloc open.
class FakeMessageListBloc extends MessageListBloc {
  FakeMessageListBloc(
    RepoPage<BaseMessage> page, {
    User? user,
    Group? group,
    int? parentMessageId,
  }) : this._(
         _FakeMessageListRepository(page),
         user: user,
         group: group,
         parentMessageId: parentMessageId,
       );

  FakeMessageListBloc._(
    _FakeMessageListRepository repository, {
    super.user,
    super.group,
    super.parentMessageId,
  }) : super(
         getMessagesUseCase: GetMessagesUseCase(repository),
         loadOlderMessagesUseCase: LoadOlderMessagesUseCase(repository),
         loadNewerMessagesUseCase: LoadNewerMessagesUseCase(repository),
         markAsReadUseCase: MarkAsReadUseCase(repository),
         markAsDeliveredUseCase: message_list.MarkAsDeliveredUseCase(
           repository,
         ),
         markAsUnreadUseCase: MarkAsUnreadUseCase(repository),
         getLoggedInUserUseCase: message_list.GetLoggedInUserUseCase(
           repository,
         ),
         disableSDKListeners: true,
       );
}

// ---------------------------------------------------------------------------
// Message composer
// ---------------------------------------------------------------------------

/// A [MessageComposerRepository] that never reaches the SDK. The composer
/// takes no bloc: it builds its own from `MessageComposerServiceLocator`,
/// where [useFakeComposer] installs this. Nothing in the properties sends,
/// but a stray tap must not go to the network.
class FakeMessageComposerRepository implements MessageComposerRepository {
  @override
  Future<Result<TextMessage>> sendTextMessage(TextMessage message) async =>
      Success(message);

  @override
  Future<Result<MediaMessage>> sendMediaMessage(MediaMessage message) async =>
      Success(message);

  @override
  Future<Result<CustomMessage>> sendCustomMessage(
    CustomMessage message,
  ) async => Success(message);

  @override
  Future<Result<BaseMessage>> editMessage(BaseMessage message) async =>
      Success(message);

  @override
  Future<Result<void>> startTyping({
    required String receiverUid,
    required String receiverType,
  }) async => const Success(null);

  @override
  Future<Result<void>> endTyping({
    required String receiverUid,
    required String receiverType,
  }) async => const Success(null);

  @override
  Future<Result<User?>> getLoggedInUser() async => Success(kMe);
}

/// Installs [FakeMessageComposerRepository] in the composer's service
/// locator before each test of the enclosing group, and resets it after.
void useFakeComposer() {
  setUp(() {
    MessageComposerServiceLocator.instance.reset();
    MessageComposerServiceLocator.instance.setup(
      repository: FakeMessageComposerRepository(),
    );
  });
  tearDown(MessageComposerServiceLocator.instance.reset);
}

// ---------------------------------------------------------------------------
// Message information
// ---------------------------------------------------------------------------

class _FakeMessageInformationRepository
    implements MessageInformationRepository {
  _FakeMessageInformationRepository(this.page);

  final RepoPage<MessageReceipt> page;

  @override
  Future<Result<List<MessageReceipt>>> fetchMessageReceipts(int messageId) =>
      page.answer();
}

/// [MessageInformationBloc] for [message], fed [receipts]. The sheet does
/// not start an injected bloc, so this one starts itself. Close it (see
/// [ownBloc]).
class FakeMessageInformationBloc extends MessageInformationBloc {
  FakeMessageInformationBloc(
    BaseMessage message,
    RepoPage<MessageReceipt> receipts,
  ) : super(
        fetchMessageReceiptsUseCase: FetchMessageReceiptsUseCase(
          _FakeMessageInformationRepository(receipts),
        ),
      ) {
    add(InitializeMessageInformation(parentMessage: message));
  }
}

/// Receipt [i] for group message [messageId]: a generated member who has
/// received it and maybe read it.
MessageReceipt genReceipt(Random r, int messageId, int i) {
  final sent = DateTime.utc(2026, 11, 3, 9, 41);
  final delivered = sent.add(Duration(minutes: r.between(1, 600)));
  final read = r.nextBool()
      ? delivered.add(Duration(minutes: r.between(0, 600)))
      : null;
  return MessageReceipt(
    messageId: messageId,
    sender: User(uid: 'r$i', name: genDisplayName(r)),
    receiverType: ReceiverTypeConstants.group,
    receiverId: kGroup.guid,
    timestamp: read ?? delivered,
    receiptType: read == null
        ? MessageReceipt.receiptTypeDelivered
        : MessageReceipt.receiptTypeRead,
    deliveredAt: delivered,
    readAt: read,
  );
}
