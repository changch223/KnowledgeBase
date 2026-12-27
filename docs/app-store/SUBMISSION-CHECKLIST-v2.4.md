# 提出チェックリスト — v2.4（build 10）

- [x] 単体・画面テスト、qa-reviewer の検証
- [x] PR を main にマージ
- [x] main のきれいなコピーから Archive → アップロード（Version 2.4 / Build 10、4 ターゲットとも。書き出し設定で番号の自動繰り上げを切る）
- [x] App Store Connect で 2.4 を用意する（2.3 は取り下げて差し替えた）
- [x] 言語を 4 つ追加（fr-FR / it / pt-BR / es-MX）し、文言と画像 6 枚ずつを入れる（`APP-STORE-METADATA-v2.4.md`）
- [x] 既存 7 言語の最新情報と、概要の対応言語を差し替える
- [x] ビルド 10 を選び、審査メモの版番号を直して提出。「審査待ち」を確認する

## 結果 (2026-12-26 23:12)

- 2.3 は審査待ちの間に取り下げ、2.4 / build 10 に差し替えて提出。状態は「審査待ち」。承認後は自動で公開。2.4 は 2.3 の内容をすべて含む。
- 11 ロケールの文言は、保存後に読み直して手元の文言と一致することを確認。
- 画像: fr-FR / it / pt-BR は 6 枚ずつ登録。es-MX は es-ES の画像を自動で引き継ぐ (0/10 と表示されるのが正しい)。

## 検索順位の基準値 (2026-12-26、公開中は 2.2 = 2.4 の ASO が効く前)

iTunes Search API の上位 200 件までの順位 / 返ってきた件数。App Store の実際の並びとは多少違うので、同じ方法どうしで比べる。2.4 公開の 1〜2 週間後に測り直す。

| 国 | ことば | 順位 |
|---|---|---|
| jp | まとメモ | 98/186 |
| jp | 記事 保存 | 53/185 |
| jp | 記事 まとめ | 33/142 |
| jp | 知識 整理 | 17/177 |
| jp | 自動 整理 メモ | 107/193 |
| us | knowledge base | 13/161 |
| tw | 稍後閱讀 | 141/192 |
| tw | 知識管理 | 123/169 |
| tw | 第二大腦 | 12/139 |
| cn | 第二大脑 | 26/130 |
| kr | 지식 관리 | 111/139 |
| kr | 기사 저장 | 100/123 |
| es | resumir artículos | 100/107 |
| mx | resumir artículos | 108/116 |

圏外:

- jp: あとで読む / AI 要約 / 要約 / ナレッジ / 第二の脳 / 文字起こし / メモ AI / リーディングリスト / ブックマーク / web クリップ / 読書メモ / 学習 クイズ / ニュース 要約 / PDF 要約 / オフライン AI
- us: read later / article summarizer / ai summary / second brain / save articles / bookmark manager / ai notes / web clipper / on device ai / recall / pkm / reading list / article saver / private ai / summarize pdf
- tw: AI 摘要 / 文章 收藏 / 筆記 AI / 書籤
- cn: 稍后阅读 / AI 总结 / 知识库 / 文章 收藏 / 笔记 AI
- kr: 나중에 읽기 / AI 요약 / 세컨드 브레인 / 북마크
- es: leer más tarde / segundo cerebro / notas ia / guardar artículos
- de: später lesen / artikel zusammenfassen / zweites gehirn / ki notizen / lesezeichen
- fr: lire plus tard / résumé article / résumé ia / second cerveau / notes ia / sauvegarder articles / quiz révision
- it: leggi dopo / riassunto articoli / riassunto ai / secondo cervello / appunti ai / salvare articoli
- br: ler depois / resumir artigos / resumo ia / segundo cérebro / notas ia / salvar artigos
- mx: leer después / resumen ia / segundo cerebro / guardar artículos

## 公開まわりの状態 (2026-12-26)

- AdMob「アプリの確認」: 再試行したが「app-ads.txt の情報がアカウントと一致しない」。`https://changch223.github.io/app-ads.txt` の中身は正しいパブリッシャー ID で、ストアのデベロッパー URL も同じドメイン。URL を変えた後は Google の再取得に最大 7 日ほどかかると画面に出ているので、2027-01-02 以降にもう一度押す。
- 中国本土のコンプライアンス: 「セキュリティアセスメント」「AI生成または合成コンテンツ」とも 2026-12-24 付で「有効」の表示。ただし回答は 2 件とも「いいえ」(該当する機能・サービスなし)。AI チャットがあり中国本土でも配信中なので、回答が合っているか事業者本人の確認が要る (既存アプリの期限は 2027-01-31)。ICP 番号は未設定。
