# CLAUDE.md

このファイルは、Claude Code (claude.ai/code) がこのリポジトリで作業する際のガイダンスを提供します。

## プロジェクト概要

`flutter_map` は、MapLibreを使用した地図機能とDriftによるローカルデータベース管理を備えたFlutterアプリケーションプロジェクトです。Android、iOS、Web、Linux、macOS、Windowsをサポートするマルチプラットフォームアプリです。

## 主要な依存関係

- **maplibre** (^0.3.0): Flutter用MapLibre GL - ベクトル地図レンダリング
- **drift** (^2.29.0): Dart/Flutter用の型安全な永続化ライブラリ（旧Moor）
- **flutter_lints** (^5.0.0): Flutterプロジェクト推奨のlintルール

## 開発コマンド

### アプリケーションの実行

```bash
# デフォルトデバイスで実行
flutter run

# 特定のデバイスで実行
flutter devices  # 利用可能なデバイスを一覧表示
flutter run -d <device-id>

# ホットリロード有効で実行（デフォルト）
flutter run

# リリースモードで実行
flutter run --release
```

### テスト

```bash
# すべてのテストを実行
flutter test

# 特定のテストファイルを実行
flutter test test/widget_test.dart

# カバレッジ付きでテストを実行
flutter test --coverage
```

### コード品質

```bash
# 静的解析を実行
flutter analyze

# コードをフォーマット
flutter format lib/ test/

# 変更を適用せずにフォーマットをチェック
flutter format --set-exit-if-changed lib/ test/
```

### ビルド

```bash
# Android用ビルド
flutter build apk           # リリースAPKをビルド
flutter build appbundle     # Android App Bundle（Play Store用）をビルド

# iOS用ビルド（macOSが必要）
flutter build ios

# Web用ビルド
flutter build web

# デスクトッププラットフォーム用ビルド
flutter build windows
flutter build linux
flutter build macos
```

### 依存関係の管理

```bash
# 依存関係を取得
flutter pub get

# 依存関係を更新
flutter pub upgrade

# 古い依存関係をチェック
flutter pub outdated

# ビルド成果物をクリーン
flutter clean
```

## プロジェクト構造

- **lib/**: メインアプリケーションのソースコード
  - `main.dart`: MyAppとMyHomePageウィジェットを含むエントリーポイント
- **test/**: ウィジェットテストとユニットテスト
  - `widget_test.dart`: 基本的なウィジェットテスト
- **android/**, **ios/**, **web/**, **linux/**, **macos/**, **windows/**: プラットフォーム固有のコード
- **pubspec.yaml**: プロジェクトの依存関係と設定
- **analysis_options.yaml**: flutter_lintsルールを使用したDart analyzerの設定

## アーキテクチャに関する注意事項

標準的なFlutterアプリケーションで、以下を使用しています：
- Material DesignのUIコンポーネント
- 状態管理にStatefulWidgetパターン（現在は基本的なsetStateを使用）
- 地図レンダリング機能のためのMapLibre統合
- データベース永続化のためのDrift（ボイラープレートコードにはまだ実装されていません）

## 開発環境

- **SDK要件**: Dart ^3.9.2
- **Flutterバージョン**: 3.35.6（stableチャンネル）
- **Linting**: `package:flutter_lints/flutter.yaml`設定を使用

## 重要な注意事項

- プロジェクトは`publish_to: 'none'`に設定されています - プライベートパッケージとして構成されています
- バージョンはpubspec.yamlで管理されています（現在1.0.0+1）
- プラットフォーム固有の機能が必要な場合は、それぞれのディレクトリにプラットフォーム固有の実装が存在します
