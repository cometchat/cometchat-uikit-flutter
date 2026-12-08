/// Stub blocs and a channel guard for the ENG-57743 call screens (Call
/// Buttons, Outgoing, Incoming and Ongoing Call), and the call generators
/// they are fed.
///
/// Ported from the device harness (`master_app/integration_test/device/
/// support/fake_calls.dart`, ENG-57650), which `chat_uikit/test` cannot
/// import. Each screen takes a stub through its public bloc parameter: the
/// stub holds the state a case generates and records the events the screen
/// sends; it never places, rings, answers or joins a call. The real blocs are
/// covered headlessly in `test/call_ui/`.
///
/// [PropertyCalls.use] records every call on the Calls SDK's and the
/// permission plugin's platform channels and fails the test if there is one.
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
// The stubs extend the call blocs' own base class, which the Kit does not
// re-export; flutter_bloc comes in with cometchat_chat_uikit.
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'list_screens.dart';

// ---------------------------------------------------------------------------
// Stub blocs
// ---------------------------------------------------------------------------

/// Members of the real bloc's interface a stub does not implement throw, so a
/// screen that starts relying on one fails here instead of calling the SDK.
mixin _StubMembers {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'the property stub call bloc does not implement '
    '${invocation.memberName}',
  );
}

/// Call Buttons' bloc, held at [state]; a tap is recorded, nothing placed.
class StubCallButtonsBloc extends Bloc<CallButtonsEvent, CallButtonsState>
    with _StubMembers
    implements CallButtonsBloc {
  StubCallButtonsBloc(super.state, {this.user, this.group}) {
    on<CallButtonsEvent>((event, _) => events.add(event));
  }

  @override
  final User? user;

  @override
  final Group? group;

  final List<CallButtonsEvent> events = [];
}

/// Outgoing Call's bloc, held at [state]: no ringback, nothing placed.
class StubOutgoingCallBloc extends Bloc<OutgoingCallEvent, OutgoingCallState>
    with _StubMembers
    implements OutgoingCallBloc {
  StubOutgoingCallBloc(super.state, {required this.call, this.user}) {
    on<OutgoingCallEvent>((event, _) => events.add(event));
  }

  @override
  final Call call;

  @override
  final User? user;

  final List<OutgoingCallEvent> events = [];
}

/// Incoming Call's bloc, held at [state]: no ringtone, nothing answered.
class StubIncomingCallBloc extends Bloc<IncomingCallEvent, IncomingCallState>
    with _StubMembers
    implements IncomingCallBloc {
  StubIncomingCallBloc(super.state, {required this.call, this.user}) {
    on<IncomingCallEvent>((event, _) => events.add(event));
  }

  @override
  final Call call;

  @override
  final User? user;

  final List<IncomingCallEvent> events = [];

  /// As the real bloc words it.
  @override
  String getSubtitle(BuildContext context) =>
      call.type == CallTypeConstants.videoCall
      ? CometChatLocalize.of(context).incomingVideoCall
      : CometChatLocalize.of(context).incomingAudioCall;
}

/// Ongoing Call's bloc, held at [state]. No state it is given carries the
/// Calls SDK's call view, which cannot render offline: the properties cover
/// the Kit's own screen around it (ENG-57743 scope, as ENG-57650).
class StubOngoingCallBloc extends Bloc<OngoingCallEvent, OngoingCallState>
    with _StubMembers
    implements OngoingCallBloc {
  StubOngoingCallBloc(super.state) {
    on<OngoingCallEvent>((event, _) => events.add(event));
  }

  final List<OngoingCallEvent> events = [];
}

// ---------------------------------------------------------------------------
// Generators
// ---------------------------------------------------------------------------

/// A user with a generated name (0 to 200 units of Latin, Arabic, emoji and
/// long unbroken words), and sometimes an avatar URL that is never fetched.
User genCallUser(Random r, String uid) => User(
  uid: uid,
  name: genDisplayName(r),
  avatar: r.chance(0.3) ? 'https://property-test.invalid/$uid.png' : null,
);

/// A group with a generated name.
Group genCallGroup(Random r) => Group(
  guid: 'property-call-group',
  name: genDisplayName(r),
  type: GroupTypeConstants.public,
  hasJoined: true,
);

/// An audio or video call between [kMe] and [other], placed by [kMe] when
/// [outgoing].
Call genCall(Random r, User other, {required bool outgoing}) => Call(
  sessionId: 'property-call-${r.nextInt(1 << 20)}',
  receiverUid: outgoing ? other.uid : kMe.uid,
  receiverType: CometChatReceiverType.user,
  type: r.pick(const [
    CallTypeConstants.audioCall,
    CallTypeConstants.videoCall,
  ]),
  sender: outgoing ? kMe : other,
);

// ---------------------------------------------------------------------------
// Channel guard
// ---------------------------------------------------------------------------

abstract final class PropertyCalls {
  /// Platform channels a call screen property must not reach: the Calls SDK
  /// (init, login, join) and the permission plugin (camera, microphone).
  static const List<MethodChannel> guardedChannels = [
    MethodChannel('cometchatcalls_plugin'),
    MethodChannel('flutter.baseflow.com/permissions/methods'),
  ];

  /// `channel:method` for every call on a [guardedChannels] channel.
  static final List<String> channelCalls = [];

  static void install() {
    channelCalls.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in guardedChannels) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        channelCalls.add('${channel.name}:${call.method}');
        return null;
      });
    }
  }

  static void uninstall() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in guardedChannels) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  }

  /// Installs the recorders before each test of the enclosing group and
  /// fails the test after it if a screen reached a guarded channel.
  static void use() {
    setUp(install);
    tearDown(() {
      final reached = List.of(channelCalls);
      uninstall();
      expect(
        reached,
        isEmpty,
        reason: 'a call screen reached the Calls SDK or permission plugin',
      );
    });
  }
}

// ---------------------------------------------------------------------------
// The properties, declared once for every call screen
// ---------------------------------------------------------------------------

/// One generated call-screen case: what [build] shows (a fresh screen with a
/// fresh stub bloc each time it is called), the width and the text scale.
class CallCase {
  CallCase(this.description, this.build, this.width, this.textScale);

  final String description;
  final Widget Function() build;
  final double width;
  final double textScale;

  @override
  String toString() => 'width: $width, text scale: $textScale, $description';
}

/// Declares the ENG-57743 properties for a call screen called [name]:
///
/// 1. every generated case (data and state, see [gen]) renders with no
///    overflow and no other framework error, at any width in [280, 1024],
///    any text scale in [1.0, 2.0], in LTR and RTL;
/// 2. what [leading] finds sits at its mirrored position under RTL, within
///    1 px ([edgeOnly]: only the edge it is anchored to, for an element
///    whose width changes with the locale; [centre]: only its centre, for a
///    centred element whose width does). [mirrorSkip] names the ticket
///    of a product bug that skips it.
void callScreenProperties({
  required String name,
  required CallCase Function(Random r) gen,
  required Finder Function() leading,
  required String leadingName,
  bool edgeOnly = false,
  bool centre = false,
  String? mirrorSkip,
  List<KnownBug> known = const [],
}) {
  group('$name (property)', () {
    useListScreenHarness();
    PropertyCalls.use();

    testWidgets('any generated call and state renders without overflow', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, gen, (c) async {
        for (final dir in TextDirection.values) {
          final errors = await pumpListScreen(
            tester,
            c.build(),
            width: c.width,
            direction: dir,
            textScale: c.textScale,
          );
          expectNoErrors(
            errors,
            on: '$name ${dir.name} at ${c.width} × ${c.textScale}',
            known: known,
          );
        }
      });
    });

    final mirrorName = 'the $leadingName mirrors under RTL';
    testWidgets(
      mirrorSkip == null ? mirrorName : '$mirrorName (skipped: $mirrorSkip)',
      skip: mirrorSkip != null,
      (tester) async {
        addTearDown(tester.view.reset);
        await forAllScreens(tester, gen, (c) async {
          expectNoErrors(
            await pumpListScreen(tester, c.build(), width: c.width),
            on: '$name ltr at ${c.width}',
            known: known,
          );
          final ltr = rectsOf(leading());
          expectNoErrors(
            await pumpListScreen(
              tester,
              c.build(),
              width: c.width,
              direction: TextDirection.rtl,
            ),
            on: '$name rtl at ${c.width}',
            known: known,
          );
          final rtl = rectsOf(leading());
          if (centre) {
            expect(ltr, isNotEmpty, reason: 'no $leadingName in LTR');
            expect(rtl.length, ltr.length, reason: 'same $leadingName count');
            for (var i = 0; i < ltr.length; i++) {
              expect(
                rtl[i].center.dx,
                moreOrLessEquals(c.width - ltr[i].center.dx, epsilon: 1.0),
                reason:
                    '$leadingName $i is centred at ${ltr[i].center.dx} in LTR, '
                    'so in RTL at ${c.width - ltr[i].center.dx}, not '
                    '${rtl[i].center.dx}',
              );
            }
            return;
          }
          expectMirrored(
            ltr,
            rtl,
            c.width,
            what: leadingName,
            edgeOnly: edgeOnly,
          );
        });
      },
    );
  });
}
