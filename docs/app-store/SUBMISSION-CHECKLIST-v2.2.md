# 提出チェックリスト — v2.2（build 7）

前提: v2.1（build 6）の審査が終わっていること。**2.2 の内容は 2.1 のページに入れない**（2.1 は「広告なし」と書いてある）。

## 1. AdMob（2026-12-25 設定済み）

- アプリ ID `ca-app-pub-9275380963550837~9077362209` / バナー `home_banner` = `ca-app-pub-9275380963550837/6123895803`
- app-ads.txt は `https://changch223.github.io/app-ads.txt` にある。ストアのマーケティング URL を `https://changch223.github.io/` にして、2.2 の公開後に AdMob で「アプリを確認」を押す
- 欧州向けの同意メッセージは、ほかのアプリと共用のものにこのアプリを足す。IDFA の説明メッセージは作らない（アプリが直接 ATT を出すため、二重になる）

## 2. ID の場所

- `KnowledgeBase` ターゲットのビルド設定 `ADMOB_APP_ID` / `ADMOB_HOME_BANNER_ID`。Release だけ本番、Debug は Google のテスト ID（自分の本番広告を押すと規約違反になる）

## 3. App のプライバシー（App Store Connect）

2.1 までの「データを収集していません」から変わる。Google Mobile Ads SDK 13.13.0 に同梱の申告に合わせる:

| データ | 用途 | ユーザーに紐づくか |
|---|---|---|
| おおよその場所 | サードパーティ広告・デベロッパ広告・アナリティクス | はい |
| デバイス ID（**トラッキングに使う: はい**） | 同上 | はい |
| 製品の操作 | 同上 | はい |
| 広告データ | 同上 | はい |
| クラッシュデータ | アナリティクス | いいえ |
| パフォーマンスデータ | サードパーティ広告・デベロッパ広告・アナリティクス | いいえ |
| その他の診断データ | 同上 | いいえ |

**デバイス ID は「トラッキングに使う = はい」で申告する**（2026-12-25 決定。SDK 自身の申告と同じ）。そのため、初めて広告を出す前に追跡の許可（ATT）を求める。ほかの項目は「トラッキングに使う = いいえ」。

## 4. 公開ページ

- [ ] この版の PR を main にマージ → `docs/privacy-policy.md` と `docs/support.md` が公開される（どちらも「2.2 以降」と版を明記してあるので、2.1 の公開中でも内容は正しい）

## 5. ビルドと提出

- [ ] 実機で確認: 長い記事を保存 → 整理中にほかのアプリへ移る → 1〜2 分後に戻る → 続きから進み、最後まで終わる
- [ ] Archive → アップロード（Version 2.2 / Build 7）
- [ ] App Store Connect で 2.2 を作り、`APP-STORE-METADATA-v2.2.md` を 7 言語に貼る（プロモーション・概要・最新情報）
- [ ] スクリーンショットは 2.1 のものを使う（広告は写っていない。画面の構成は同じ）
- [ ] 年齢制限の質問: 「広告」を **はい** に変更
- [ ] 審査メモは v2.1 のものに次を足す:

```
Version 2.2 adds one Google AdMob banner in the Knowledge tab. To see the ad and the App Tracking Transparency prompt: save one article as described above, wait until a topic card appears in the Knowledge tab, and scroll to it. The prompt appears once, before the first ad is requested. If tracking is declined, only non-personalized ads are requested. The user's saved content is never passed to the ad SDK. AI processing still runs entirely on-device.
```
