# Text Extractor for macOS

完全オフラインで動く、PowerToys Text Extractor 風の macOS メニューバーアプリです。

日本語、英語、ロシア語、ウクライナ語の横書きテキストに対応します。

## 操作

1. Text Extractor を起動し、初回だけ「画面収録」を許可します。
2. `⌃⇧T` を押します。
3. 読み取りたい範囲をドラッグします。
4. 「コピーしました」と表示されたら、元のアプリで `⌘V` を押します。

右クリックまたは `Esc` で範囲選択をキャンセルできます。ショートカットと文字整形はメニューバーから変更できます。

## プライバシー

- OCR は Apple Vision を使用し、端末内だけで処理します。
- App Sandbox を有効化し、ネットワーク権限を付与していません。
- 画面画像と認識文字列をファイルやログへ保存しません。
- 認識に成功した文字列だけをシステムクリップボードへ書き込みます。

## ビルド

```sh
./scripts/check.sh
./scripts/build-app.sh
```

現在のローカル環境に合わせ、既定では Command Line Tools の macOS 15.4 SDK を使用します。成果物は `outputs/Text Extractor.app` です。
