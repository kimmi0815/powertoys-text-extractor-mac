# Text Extractor 1.0.1 検証記録

- 対象: Apple Silicon / macOS 14 以降
- ビルド: SwiftPM release、macOS 15.4 SDK 明示
- 署名: ローカル ad-hoc 署名、`codesign --verify --deep --strict` 合格
- App Sandbox: 有効。ネットワーク entitlement なし
- バイナリ: arm64、外部ライブラリ依存なし
- 自動検査: 座標変換、全ドラッグ方向、Retina 2x・1.5x、行順、日英混在、段落、箇条書き、ハイフン、NFC、古い世代の破棄など25件合格
- Vision実動検査: 署名済みアプリバンドル内で生成した英語・日本語画像を `.accurate` OCRへ通し、計27件合格
- UI実機検査: `⌃⇧T` による即時オーバーレイ表示と `Esc` キャンセルを確認
- macOS 26.5.1 回帰検査: `NSPanel` 初期化クラッシュを修正し、全画面オーバーレイの生成・破棄後も常駐継続を確認
- リリースガード: デバッグ専用検査入口が最終バイナリに含まれないことを確認

画面収録許可はmacOSが署名ハッシュ単位で管理するため、最終成果物を `/Applications` に置いてから一度だけ許可してください。その後、TextEditなどで `⌃⇧T` → ドラッグ → `⌘V` を確認できます。
