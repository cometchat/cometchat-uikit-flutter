import Flutter
import UIKit

/// Tells Flutter the language of the keyboard the user has selected, so the
/// composer's cursor and alignment can follow it on iOS (RTL, 16 Nov).
///
/// Flutter can't see the keyboard language. iOS announces every switch with
/// `UITextInputMode.currentInputModeDidChangeNotification`; on each one, and
/// when the keyboard comes up, this reads the focused field's
/// `textInputMode.primaryLanguage` ("ar", "en-US", "emoji", "dictation") and
/// sends it on the `cometchat_chat_uikit/keyboard` channel. Dart keeps the
/// last written language when the emoji keyboard or dictation comes up.
final class KeyboardLanguageBridge: NSObject {
    private let channel: FlutterMethodChannel
    private var observing = false

    init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(
            name: "cometchat_chat_uikit/keyboard",
            binaryMessenger: messenger
        )
        super.init()
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return result(nil) }
            switch call.method {
            case "startKeyboardLanguage":
                self.startObserving()
                result(Self.currentLanguage())
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func startObserving() {
        guard !observing else { return }
        observing = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(languageMayHaveChanged),
            name: UITextInputMode.currentInputModeDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(languageMayHaveChanged),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
    }

    @objc private func languageMayHaveChanged() {
        // The focused field's input mode is updated after the notification
        // is posted; read it on the next turn of the run loop.
        DispatchQueue.main.async { [weak self] in
            self?.channel.invokeMethod("keyboardLanguage", arguments: Self.currentLanguage())
        }
    }

    /// The primary language of the focused field's keyboard, or nil when no
    /// field is focused.
    private static func currentLanguage() -> String? {
        return FirstResponderFinder.find()?.textInputMode?.primaryLanguage
    }
}

/// Finds the current first responder by sending an action to nil, which
/// UIKit delivers to the first responder.
private enum FirstResponderFinder {
    private static weak var found: UIResponder?

    static func find() -> UIResponder? {
        found = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.cometchat_captureFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        return found
    }

    fileprivate static func capture(_ responder: UIResponder) {
        found = responder
    }
}

extension UIResponder {
    @objc fileprivate func cometchat_captureFirstResponder() {
        FirstResponderFinder.capture(self)
    }
}
