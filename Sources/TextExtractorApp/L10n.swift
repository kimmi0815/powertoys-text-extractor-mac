import Foundation

enum L10n {
    private static var usesJapanese: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("ja") == true
    }

    static func value(ja: String, en: String) -> String {
        usesJapanese ? ja : en
    }

    static let extract = value(ja: "テキストを抽出", en: "Extract Text")
    static let changeShortcut = value(ja: "ショートカットを変更…", en: "Change Shortcut…")
    static let formatting = value(ja: "文字の整形", en: "Text Formatting")
    static let smartCleanup = value(ja: "安全な自動整形", en: "Safe Smart Cleanup")
    static let preserveLayout = value(ja: "レイアウトを維持", en: "Preserve Layout")
    static let launchAtLogin = value(ja: "ログイン時に起動", en: "Launch at Login")
    static let quit = value(ja: "Text Extractorを終了", en: "Quit Text Extractor")

    static let copied = value(ja: "コピーしました", en: "Copied")
    static let selectionOverlay = value(
        ja: "ドラッグして文字の範囲を選択。Escでキャンセル。",
        en: "Drag to select text. Press Escape to cancel."
    )
    static let noText = value(ja: "テキストを認識できませんでした", en: "No text recognized")
    static let captureFailed = value(ja: "画面を読み取れませんでした", en: "Could not read the screen")
    static let clipboardFailed = value(ja: "クリップボードへコピーできませんでした", en: "Could not copy to the clipboard")
    static let hotKeyUnavailable = value(ja: "このショートカットは使用中です", en: "That shortcut is already in use")

    static let permissionTitle = value(ja: "画面上の文字を読み取る", en: "Read text from your screen")
    static let permissionBody = value(
        ja: "選択した範囲だけを、このMac上で認識します。画像や文字が保存・送信されることはありません。",
        en: "Only the region you select is recognized on this Mac. Images and text are never saved or sent."
    )
    static let permissionDeniedBody = value(
        ja: "システム設定の「画面とシステムオーディオ録音」で Text Extractor を許可してください。",
        en: "Allow Text Extractor in System Settings under Screen & System Audio Recording."
    )
    static let allowScreenRecording = value(ja: "画面収録を許可", en: "Allow Screen Recording")
    static let openSystemSettings = value(ja: "システム設定を開く", en: "Open System Settings")
    static let notNow = value(ja: "あとで", en: "Not Now")
    static let done = value(ja: "完了", en: "Done")

    static let shortcutTitle = value(ja: "ショートカット", en: "Shortcut")
    static let shortcutInstruction = value(
        ja: "ボタンを押してから、新しいキーの組み合わせを入力します。Control または Command を含めてください。",
        en: "Click the button, then press a new key combination. Include Control or Command."
    )
    static let pressShortcut = value(ja: "キーを入力…", en: "Press shortcut…")
    static let shortcutNeedsModifier = value(
        ja: "Control または Command を含む組み合わせを使用してください。",
        en: "Use a combination that includes Control or Command."
    )
    static let loginItemFailed = value(
        ja: "ログイン項目を変更できませんでした",
        en: "Could not update the login item"
    )
}
