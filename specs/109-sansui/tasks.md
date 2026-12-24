# spec 109 — 山水クイズ (v2.1 / build 5)

公開中は v2.0 (2026-11-26〜)。次は v2.1 として出す。

## 済
- 作問 (`SansuiQuiz`)・濃さの記録 (`SansuiProgress`)・見本 (`StarterPacks.json` 7 言語)・山水の描画・クイズ画面・共有・評価依頼・初回体験・記事の仮画像・7 言語の文言・version 2.1 (5)
- SansuiTests 14 件 PASS (その後、見本を誤答に使わない修正と assert を追加。再実行はまだ)
- SansuiUITests 3 件 PASS (シミュレータ)

## 残 (この順)
1. **要調査**: 起動直後のシミュレータで、1 問目に答えてから 2 問目まで約 22 秒かかった (2 回目の起動では約 3 秒)。
   その前の実行では 20 秒待っても結果が出ず失敗した。触覚 (`UINotificationFeedbackGenerator`) の初期化を疑っているが未確認。実機でも確かめる。
2. 全単体テスト・V3RedesignUITests・SaveArticleUITests・Release ビルド (どれも未実行)
3. 書架トピックの扱い (要点が空なので、今は山にも出題にも出ない。設計は「子から出題・子の濃さを集計」)、「すべての山」画面 (未実装)
4. 初回画面で月がステータスバーに重なる
5. qa-reviewer による別体検証 → 修正
6. `ScreenShot/capture.sh`・`build.py`・`render.sh` に quiz 画面を追加し、7 言語 × 4 サイズを再生成 (山水を 1 枚目に)
7. `docs/app-store/APP-STORE-METADATA-v2.1.md`・提出チェックリスト・support.md・CLAUDE.md の更新
8. PR #87 (公開済み 2.0 相当) と本ブランチを main へ → archive → upload → App Store Connect で審査提出
   (配布署名の export は 2.0 で成功確認済み。アップロードと App Store Connect のログイン状態は未確認)

## 決めたこと
- 減点・連続記録・通知なし。`recordUnderstood` は使わない (updatedAt の変更と隣への波及を避ける)
- 見本は自分のトピックの誤答に使わない (「家計と投資」と「お金」が並ぶと両方正解になり得る)
- 海外名の変更・Private Cloud Compute・山水ウィジェットは 2.1 に入れない
