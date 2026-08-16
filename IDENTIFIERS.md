# 識別子まとめ

App Store Connect に登録するときは、以下をそのまま使ってください。

## App ID（Bundle ID）

```
com.kuroki.cursorhalo
```

- Xcode: ターゲット → Signing & Capabilities → Bundle Identifier
- Apple Developer: Certificates, Identifiers & Profiles → Identifiers → App IDs
- **一度 App Store Connect に登録すると変更できません**

旧値の `com.kuroki.admob.Cursor-Halo` から変更済みです。テンプレート由来の `admob` が入っていたためです。

## 課金ID（In-App Purchase Product ID）

```
com.kuroki.cursorhalo.pro
```

- 種別: **非消耗型（Non-Consumable）**
- 参照名: `Pro Unlock`
- 価格: 日本 ¥1,200 前後 / 米国 $8.99 前後
- コード上の定義: `Store.swift` の `Store.proProductID`
- テスト設定: `CursorHalo.storekit`

この3か所（App Store Connect / `Store.swift` / `CursorHalo.storekit`）が**完全一致**していないと、商品が読み込めず購入ボタンが無反応になります。

## その他

| 項目 | 値 |
|---|---|
| Team ID | `QQ3U7MH9P9` |
| App名（英語 / 主言語） | Cursor Halo |
| App名（日本語） | カーソルスポット |
| バージョン | 1.0 |
| ビルド番号 | 1 |
| 最低OS | macOS 14.0 |
| カテゴリ | 仕事効率化 (Productivity) |

## 変更後にやること

Bundle ID を変えたので、Xcode で署名を作り直す必要があります。

1. Xcode を再起動、またはプロジェクトを開き直す
2. ターゲット → Signing & Capabilities で Bundle Identifier が `com.kuroki.cursorhalo` になっているか確認
3. 「Automatically manage signing」が有効なら、Xcode が新しいプロビジョニングプロファイルを自動生成します
4. ⇧⌘K（Clean Build Folder）→ ⌘R

すでに古い Bundle ID でアプリを起動していた場合、設定（UserDefaults）は別の場所に保存されるためリセットされます。テストのやり直しが必要です。
