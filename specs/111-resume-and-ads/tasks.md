# spec 111 — 整理の自動再開 + ホームの広告 1 枠（v2.2 / build 7）

## 背景
2026-12-25 の実機ログ: 30 分割の記事の 14 個目から iOS の AI 利用制限 (rate limit) が続き、残りを全部 3 回ずつ失敗させたうえ、13/30 のまま「一部成功」で完了。途中経過も消え、二度と読み直されなかった。

## A. 再開
- `AIUsageLimit`（LanguageModelSessionProtocol.swift）: 型と文言で判定。実機の `String(describing:)` は case 名ではなく "Request has been rate limited…"。生成文を含む説明文に反応しないよう先頭一致のみ。
- `FoundationModelGate`: 利用制限は再試行しない。
- 抽出: 制限が出たら `.pending` に戻し `chunkProgress` を残す（chunk / 中間まとめ / 最終まとめ / 単発）。hook は走らせない。`backfillAll` も止める。
- トピック: 今あるまとめを簡易版で上書きせず `isStale` のまま。階層抽出の失敗は `PendingConceptIngestStore` に控える。タグは「その他」で確定しない。
- `AIResumeCoordinator`: 前面復帰時に、記事 → トピック → 過去記事の読み直し。前面のまま制限されたら 60 / 180 / 600 秒後に再試行し、その後は次の復帰を待つ。
- 過去分の読み直し: 一度だけ対象を選び（`IncompleteArticleQueue.isIncomplete`）、1 回に 3 本まで。終わるまで今の内容を表示し続ける。

## B. 広告
- Google Mobile Ads 13.13.0（SPM、アプリ本体のみ）+ UMP。ホームの 3 つ目のトピックの後ろ（足りなければ最後のトピックの後ろ）に 1 枠。高さ上限 120。届かなければ高さ 0。
- トピックがまだ無い人・初回体験・クイズ・記事・AI への質問・検索には出さない。
- 記事・URL・タグ・トピック・質問を広告の要求に渡さない（`AdsManager.makeRequest`、テストで固定）。
- 同意 (UMP) → 追跡の許可 (ATT) → SDK 起動。許可されたときだけ興味に合わせた広告、それ以外はパーソナライズなし。広告用の独自 ID と位置情報は常にオフ、内容は G 指定、音なし。
- Release は本番 ID、Debug は Google のテスト ID。テスト ID のままの配信版では SDK を起動しない（`AdConfiguration.canServe`）。
- 撮影デモで確認: `-screenshotDemo YES -showTestAds YES`（許可画面も見るなら `-askTracking YES`）。

## 残り
- 実機: 整理中に裏へ → 戻って続きから。
- 2.2 の公開後、AdMob で「アプリを確認」。
