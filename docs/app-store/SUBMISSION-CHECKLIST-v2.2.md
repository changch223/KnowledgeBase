# 提出チェックリスト — v2.2（build 7）

前提: v2.1（build 6）の審査が終わっていること。**2.2 の内容は 2.1 のページに入れない**（2.1 は「広告なし」と書いてある）。

## 1. AdMob（開発者本人の作業）

- [ ] [AdMob](https://apps.admob.com) に登録し、アプリ（iOS、App Store ID `6785236967`）を追加
- [ ] 広告ユニットを作る: 種類 **バナー**、名前は「ホーム」など
- [ ] 次の 2 つを控える: アプリ ID `ca-app-pub-…~…` / 広告ユニット ID `ca-app-pub-…/…`（どちらも公開してよい値）
- [ ] 「プライバシーとメッセージ」で **欧州の規制（GDPR）** のメッセージを作って公開。作らないと、その地域では広告が出ない
- [ ] 「プライバシーとメッセージ」の **IDFA のメッセージは作らない**（作ると追跡の許可を求める画面が出る）
- [ ] AdMob の app-ads.txt は、App Store に載せたマーケティング URL のドメインに置く必要がある。いまは note.com なので置けない。広告は出るが、配信が制限されることがある

## 2. 本番 ID を入れる

- [ ] `KnowledgeBase.xcodeproj` の `KnowledgeBase` ターゲット、**Release だけ** `ADMOB_APP_ID` と `ADMOB_HOME_BANNER_ID` を本番の値に替える
- Debug はテスト ID のまま。自分の本番広告を自分で押すと、AdMob の規約違反になる
- 入れ忘れても配信版にテスト広告は出ない（広告そのものが出ない）

## 3. App のプライバシー（App Store Connect）

2.1 までの「データを収集していません」から変わる。Google Mobile Ads SDK 13.13.0 に同梱の申告に合わせる:

| データ | 用途 | ユーザーに紐づくか |
|---|---|---|
| おおよその場所 | サードパーティ広告・デベロッパ広告・アナリティクス | はい |
| デバイス ID | 同上 | はい |
| 製品の操作 | 同上 | はい |
| 広告データ | 同上 | はい |
| クラッシュデータ | アナリティクス | いいえ |
| パフォーマンスデータ | サードパーティ広告・デベロッパ広告・アナリティクス | いいえ |
| その他の診断データ | 同上 | いいえ |

**未決: デバイス ID を「トラッキングに使う」と答えるか。**
SDK 自身の申告はデバイス ID だけ「トラッキングに使う = はい」。はいと答えると、Apple の決まりで追跡の許可（ATT）を求める画面が必要になる。
本アプリはパーソナライズなし・広告用の独自 ID オフ・ATT なしで作ってあり、IDFA は取得できない。どちらで申告するかは開発者本人が決める。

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
Version 2.2 shows one Google AdMob banner in the Knowledge tab, after the third topic. It appears only when at least three topics exist, so it may not be visible on a fresh install. Only non-personalized ads are requested, and the user's saved content is never passed to the ad SDK. AI processing still runs entirely on-device.
```
