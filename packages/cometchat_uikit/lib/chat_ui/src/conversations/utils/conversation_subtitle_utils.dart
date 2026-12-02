import 'package:flutter/material.dart';
import '../../../../shared_ui/cometchat_uikit_shared.dart';
import '../../../../shared_ui/cometchat_uikit_shared.dart' as cc;
import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:cometchat_chat_uikit/src/locale_format.dart';

/// Utility class for building conversation subtitle widgets.
/// These methods are only used by the conversations module.
class ConversationSubtitleUtils {
  static String getLastConversationMessage(
    Conversation conversation,
    BuildContext context,
  ) {
    return ConversationUtils.getLastConversationMessage(conversation, context);
  }

  static Widget getLastConversationWidget(
    Conversation conversation,
    BuildContext context,
    Color? iconColor,
  ) {
    return ConversationUtils.getLastConversationIcon(
      conversation,
      context,
      iconColor,
    );
  }

  static Widget getConversationSubtitle(
    Conversation conversation,
    BuildContext context,
    TextStyle? subtitleStyle,
    Color? iconColor, {
    AdditionalConfigurations? additionalConfigurations,
  }) {
    final colorPalette = CometChatThemeHelper.getColorPalette(context);
    final typography = CometChatThemeHelper.getTypography(context);
    TextStyle subtitleStyle0 = TextStyle(
      overflow: TextOverflow.ellipsis,
      color: colorPalette.textSecondary,
      fontSize: typography.body?.regular?.fontSize,
      fontWeight: typography.body?.regular?.fontWeight,
      fontFamily: typography.body?.regular?.fontFamily,
      letterSpacing: 0,
    ).merge(subtitleStyle);

    BaseMessage? lastMessage = conversation.lastMessage;
    String? messageCategory = lastMessage?.category;

    final spacing = CometChatThemeHelper.getSpacing(context);

    if (messageCategory == null || lastMessage == null) {
      return Text(
        Translations.of(context).tapToStartConversation,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: subtitleStyle0,
      );
    } else if (lastMessage.deletedBy != null &&
        lastMessage.deletedBy!.trim() != '') {
      return Row(
        children: [
          Icon(
            Icons.block,
            color: iconColor ?? colorPalette.iconSecondary,
            size: 16,
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: spacing.padding ?? 0),
              child: Text(
                Translations.of(context).thisMessageDeleted,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: subtitleStyle0,
              ),
            ),
          ),
        ],
      );
    } else {
      String? prefix;
      if (conversation.conversationWith is Group) {
        if ((lastMessage.category == MessageCategoryConstants.action &&
                lastMessage.type == MessageTypeConstants.groupActions) ||
            (lastMessage.category == MessageCategoryConstants.custom &&
                lastMessage.type == MessageTypeConstants.meeting)) {
          prefix = "";
        } else if (lastMessage.sender?.uid !=
            CometChatUIKit.loggedInUser?.uid) {
          // The name keeps its own direction inside the line (FL3.1).
          prefix = "${isolatedAt(context, lastMessage.sender?.name ?? '')}: ";
        } else {
          prefix = "${isolatedAt(context, cc.Translations.of(context).you)}: ";
        }
      }

      // A media message with a caption renders its preview with markdown /
      // mentions (like the search list), while keeping the leading type icon.
      // (Text messages keep their own formatted path below, which formats the
      // RAW text rather than the markdown-stripped preview string.)
      final bool formatMediaCaption =
          additionalConfigurations?.textFormatters != null &&
          additionalConfigurations!.textFormatters!.isNotEmpty &&
          lastMessage is MediaMessage &&
          (lastMessage.caption?.trim().isNotEmpty ?? false);

      // What someone typed (a text message, a caption, a card's text)
      // follows the screen's direction, as the design's conversation item
      // does (Phase 4 decision D-c). Every other preview is text the kit
      // writes in its own language ("3 Images", "Sticker", a call, an
      // action): it reads in that language's direction, lined up with the
      // screen's start, with any name in it sealed (decision D-d). Arabic
      // reads right to left, as the design's action labels do; English stays
      // left to right in a kit set to RTL, like the dates (FL3.1).
      final bool typed =
          lastMessage is TextMessage ||
          (lastMessage is MediaMessage &&
              (lastMessage.caption?.trim().isNotEmpty ?? false)) ||
          (lastMessage is CardMessage &&
              (lastMessage.getText()?.isNotEmpty ?? false));
      final bool kitSentence = !typed;

      Widget previewText() {
        final preview = getLastConversationMessage(conversation, context);
        if (!formatMediaCaption) {
          return Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: subtitleStyle0,
            textDirection: kitSentence
                ? textDirectionOfLocale(kitLocaleOf(context))
                : null,
            textAlign: kitSentence
                ? screenStartAlign(context)
                : TextAlign.start,
          );
        }
        final formatters = additionalConfigurations.textFormatters!;
        for (final f in formatters) {
          if (f is CometChatMentionsFormatter) f.message = lastMessage;
        }
        return RichText(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            style: subtitleStyle0,
            children: FormatterUtils.buildTextSpan(
              preview,
              formatters,
              context,
              BubbleAlignment.left,
              forConversation: true,
              textStyle: subtitleStyle0,
            ),
          ),
          textScaler: MediaQuery.textScalerOf(context),
        );
      }

      if (additionalConfigurations != null &&
          additionalConfigurations.textFormatters != null &&
          additionalConfigurations.textFormatters!.isNotEmpty &&
          lastMessage is TextMessage) {
        String text = (lastMessage).text;
        final hasPrefix = prefix != null && prefix.isNotEmpty;
        final content = FormatterUtils.buildTextSpan(
          text,
          additionalConfigurations.textFormatters,
          context,
          BubbleAlignment.left,
          forConversation: true,
          textStyle: subtitleStyle0,
        );

        // The line follows the screen's direction, as the design's
        // conversation item does (Phase 4 decision D-c); a "Name: " prefix
        // sits at its start with the name sealed (FL3.1).
        return RichText(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          text: TextSpan(
            text: hasPrefix ? prefix : null,
            style: subtitleStyle0,
            children: content,
          ),
          textScaler: MediaQuery.textScalerOf(context),
        );
      } else {
        Widget? icon;

        if (prefix != null && prefix.isNotEmpty) {
          icon = getLastConversationWidget(conversation, context, iconColor);
          return Row(
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: spacing.padding ?? 0,
                  ),
                  child: Text(
                    prefix,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle0,
                  ),
                ),
              ),
              icon,
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: spacing.padding ?? 0,
                  ),
                  child: previewText(),
                ),
              ),
            ],
          );
        }

        icon = getLastConversationWidget(conversation, context, iconColor);
        return Row(
          children: [
            icon,
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: spacing.padding ?? 0,
                ),
                child: previewText(),
              ),
            ),
          ],
        );
      }
    }
  }
}
