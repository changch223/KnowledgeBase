# App Store Connect メタデータ 一括コピペ表 — v2.3（7 ロケール）

対象バージョン: **2.3** / build **8**。公開中は **v2.2（2026-12-26 日本時間）**。
v2.2 版からの変更: 「このバージョンの最新情報」に加え、ASO のため名前・サブタイトル・プロモーション・概要の冒頭と順番・キーワード・カテゴリ（主: 仕事効率化 / 副: ユーティリティ）・スクリーンショットの順番と見出しを変更。URL とプライバシーの回答はそのまま。
キーワードには、名前とサブタイトルに入っている語を重ねない（まとめて検索対象になるため）。
ロケール順序: ja → en → zh-Hans → zh-Hant → ko → es → de。文字数は `len()` の実測。

---

## 共通（ロケール非依存）

| フィールド | 値 |
|---|---|
| バージョン | `2.3` |
| 著作権 | `© 2026 Chia-Wei Chang` |
| サポート URL | `https://github.com/changch223/KnowledgeBase/blob/main/docs/support.md` |
| マーケティング URL | `https://changch223.github.io/` |
| プライバシーポリシー URL | `https://github.com/changch223/KnowledgeBase/blob/main/docs/privacy-policy.md` |
| ユーザプライバシー選択 URL | 空欄（任意。同意の変更はアプリの設定から行える） |
| App のプライバシー（データの収集） | 変更なし（v2.2 で申告済み） |
| 暗号化の申告 | 不要（`ITSAppUsesNonExemptEncryption = false` を Info.plist に設定済み） |

---

## 日本語 (ja)

### 1. 名前

```
まとメモ：あとで読む記事をAIが要約・自動整理
```
(実測 23 / 上限 30)

### 2. サブタイトル

```
Webやニュースを保存、クイズで復習
```
(実測 18 / 上限 30)

### 3. プロモーションテキスト

```
保存した記事を、AIが要約して自動で整理。聞けば出典つきで答え、3問のクイズで読んだことを思い出せます。登録不要、AIの処理はすべてiPhoneの中。見本つきで、入れてすぐ試せます。
```
(実測 91 / 上限 170)

### 4. 概要

```
記事を保存するだけ。AI が要点をまとめ、トピックごとに整理します。
聞けば、保存した記事をもとに出典つきで答えます。3問のクイズで、読んだことを思い出せます。
アカウント登録は不要。AI の処理は、すべて iPhone の中で行います。
（AI 機能には、Apple Intelligence に対応した iPhone が必要です）

■ 「あとで読む」で、終わらせない。

保存した記事、読み返せていますか？ためるだけで満足していませんか？
まとメモは、保存した記事を AI が裏側で自動的に整理し、あなただけの百科事典に育て続けるアプリです。
「あとで読む」を、ちゃんと「知識」に変えていきましょう。

■ どこからでも、ひと手間で保存

・Safari やアプリの共有シートから、記事をそのまま保存
・右上の＋から、URL を貼るだけで保存。テキスト・PDF・写真（文字認識）・音声（文字起こし）も取り込み
・英語や中国語などの記事も、自動で日本語に翻訳して整理

保存はすぐ完了。重い処理はすべて裏側で進むので、あなたを待たせません。

■ AI が、トピックごとに要点をまとめる

複数の記事をまたいで、AI が「トピック（あなた専用の Wiki）」を自動で作り、記事が増えるたびに更新します。
「ナレッジ」タブを開けば、最近保存したものと、トピックごとの要点が並んでいます。
・最重要ポイントが、開かなくても先に読める
・トピックは「定義 → 要点 → 新しく増えた記事」の順で、さっと読める
・記事がたまった大きなトピックは、詳しいトピックに分けて本棚のように整理
・関連するトピックどうしが自動でリンクし、知識がつながっていく
・どの要点も、必ず元の記事にさかのぼって確認できる
・まだ開いていない記事には、さりげなく印を表示

■ 探すのも、聞くのも、「検索」タブひとつで

「あの記事、何て書いてあったっけ？」は、「検索」タブで AI に聞くだけ。
・回答はあなたが保存した記事だけを根拠に生成
・引用番号をタップすると、まず出典をプレビュー。そのまま元記事へ
・一般知識で補うときは、はっきり明示
・キーワードで記事やトピックを探すのも同じ画面で

■ 「わたしの山水」― 思い出すほど、濃くなる

読んだトピックが、一つひとつの山になります。
保存した記事の要点から3問のクイズが生まれ、思い出せると山の墨が濃くなり、松が増えていきます。

・1回3問、約1分。答えのあとには、もとの記事を必ず表示
・間違えても、しばらく開かなくても、山は薄くなりません
・見本の問題つき。記事を保存する前でも、すぐに遊べます
・できあがった山水は、1枚の絵にして共有できます（名前を入れる山は自分で選べます）

■ AI の間違いは、ひとことで直せる

・記事詳細の「本文の表現を見直す」から、直したい点を言葉で伝えるだけ（例:「Claude Code を誤認識しています」）
・要らないトピックやタグは、いつでも編集・統合・非表示に
最終的な主導権は、いつもあなたの手に。

■ プライバシーは、設計の中心

・AI 処理は Apple Intelligence によりすべて端末内で完結
・保存した記事・トピック・質問を、開発者や広告会社に送ることはありません
・ホームに広告が1枠出ます。保存した内容は広告に使いません
・iCloud 同期はあなたのプライベートデータベースのみ

■ 7 つの言語に対応

日本語・English・简体中文・繁體中文・한국어・Español・Deutsch。画面の表示も、AI が作る要約・トピック・回答も、設定で選んだ言語で届きます。

■ 日本語ファースト、和の佇まい

明朝体の見出しと墨色、青海波の余白。開くたびに静かで心地よい、日本語のために作られた画面です。

■ 動作環境（重要）

・AI 機能（トピックの自動生成・AI への質問・要約・翻訳・自動タグ）には、Apple Intelligence が利用できる iPhone が必要です
・お使いの iPhone の設定で Apple Intelligence を有効にしてご利用ください
・Apple Intelligence が利用できない環境でも、記事の保存・検索・閲覧・タグ整理はご利用いただけます（使えない理由と対処法はアプリ内でお知らせします）

さあ、あなたの iPhone の AI を最大限に活かして、読んだものを「自分だけの知識」に変えていきましょう。
```
(実測 1895 / 上限 4000)

### 5. このバージョンの最新情報

```
まとメモ 2.3 は、山水の絵と、声の届けかたを良くしました。

・共有した「わたしの山水」の絵から、App Store のページを開けるようになりました
・設定に「ご意見・ご感想」を追加。App Store での評価と、不具合や要望の連絡先を、ここから開けます
・役に立ったと感じる区切りで、ときどき評価をお願いすることがあります
```
(実測 166 / 上限 4000)

### 6. キーワード

```
ブックマーク,リンク,クリップ,スクラップ,まとめ,ノート,知識,ナレッジ,PDF,文字起こし,翻訳,学習,勉強,読書,第二の脳,オフライン,情報収集,リスト,wiki,記録,メモ帳,管理,url
```
(実測 98 / 上限 100)

---

## English (en-US)

### 1. 名前

```
Knowledge Base: AI Read Later
```
(実測 29 / 上限 30)

### 2. サブタイトル

```
Summarize & Recall Articles
```
(実測 27 / 上限 30)

### 3. プロモーションテキスト

```
Save an article and AI sums it up by topic. Ask a question, get an answer with sources, and recall it with 3 quick questions. No account. AI runs on your iPhone.
```
(実測 161 / 上限 170)

### 4. 概要

```
Save an article. AI pulls out the key points and organizes them by topic.
Ask a question and get an answer with sources from what you saved. Then recall it with three quick questions.
No account needed. All AI runs on your iPhone (requires Apple Intelligence).

■ Knowledge that grows on its own

Just save the articles you find interesting — AI quietly compiles them into your own encyclopedia in the background.
Knowledge Base is the gentle second brain that helps you graduate from "read once, forget forever."

■ Save from anywhere, in one step

- Save articles directly from Safari or any app's Share Sheet
- Tap + in the top corner and just paste a URL to save it. Text, PDFs, photos (OCR), and audio (transcription) work too
- Articles in other languages are read as they are and organized in your chosen language — translated first only when needed

Saving finishes instantly — the heavy lifting happens in the background, so you're never kept waiting.

■ AI organizes key points by topic

AI automatically creates "topics" — your own personal wiki — across multiple articles, and updates them as you save more.
Open the Knowledge tab to see what you saved recently and the key points of each topic.
- The most important points come first, no tapping required
- Each topic reads in order: definition, key points, then what's new since you last looked
- Big topics with many articles are split into detailed subtopics, like a bookshelf
- Related topics link to each other automatically, so your knowledge connects
- Every key point can always be traced back to its original article
- Articles you haven't opened yet get a subtle dot

■ Search and ask in one place

"What did that article actually say again?" Just ask the AI from the Search tab.
- Answers are generated only from the articles you've saved
- Tap a citation number to preview the source first, then open the full article
- When general knowledge is used to fill a gap, it's always labeled clearly
- Keyword search for articles and topics lives on the same screen

■ My Ink Landscape

Every topic you read becomes a mountain. The app turns key points from your saved articles into three short questions. Recall one, and its mountain grows deeper in ink and gains pine trees.

・Three questions, about a minute. The source article is always shown after you answer
・Mountains never fade, whether you miss a question or take a long break
・Sample questions included, so you can play before saving anything
・Share your landscape as a picture. You choose which mountains show their names

■ Fix AI's mistakes in one sentence

- Tap "Review the Article Wording" on any article's detail page and describe the fix in plain language (e.g. "Claude Code is being misread as something else")
- Unwanted topics or tags can be edited, merged, or hidden anytime
You always stay in control.

■ Privacy by design

- All AI processing runs entirely on-device via Apple Intelligence
- Your saved articles, topics, and questions are never sent to the developer or advertisers
- One ad appears on the home screen. Your content is never used for ads
- iCloud sync uses only your own private database

■ 7 languages

English, Japanese, Simplified Chinese, Traditional Chinese, Korean, Spanish, and German. The interface and everything the AI writes — summaries, topics, and answers — follow the language you choose in Settings.

■ Requirements (important)

- AI features (automatic topics, asking the AI, summaries, translation, auto-tagging) require an iPhone that supports Apple Intelligence
- Please turn on Apple Intelligence in Settings before use
- Even without Apple Intelligence, you can still save, search, browse, and organize tags for your articles (the app tells you why AI is unavailable and how to fix it)

Now, put your iPhone's AI to full use and turn everything you read into knowledge that's truly your own.
```
(実測 3871 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3 improves shared landscapes and makes it easier to reach us.

・Pictures of My Ink Landscape now open the App Store page when scanned
・New Feedback section in Settings: write a review, report a problem, or suggest an idea
・From time to time, the app may ask for a rating at a natural pause
```
(実測 306 / 上限 4000)

### 6. キーワード

```
second,brain,save,bookmark,manager,link,web,clipper,reading,list,note,pkm,wiki,offline,pdf,quiz
```
(実測 95 / 上限 100)

---

## 简体中文 (zh-Hans)

### 1. 名前

```
Knowledge Base：AI知识库·稍后阅读
```
(実測 25 / 上限 30)

### 2. サブタイトル

```
保存文章自动总结，打造第二大脑
```
(実測 15 / 上限 30)

### 3. プロモーションテキスト

```
保存文章，AI 自动总结并按主题整理。提问就能得到附出处的回答，再用3道小测验想起读过的内容。无需注册，AI 全部在 iPhone 上运行。附带示例，下载后马上就能试。
```
(実測 84 / 上限 170)

### 4. 概要

```
只需保存文章，AI 就会总结要点，并按主题整理。
提问时，会根据你保存的文章给出附出处的回答。再用3道小测验，想起读过的内容。
无需注册账号，AI 处理全部在 iPhone 上完成。
（AI 功能需要支持 Apple Intelligence 的 iPhone）

■ 读过的知识，自动生长

只需保存你感兴趣的文章，剩下的交给 AI——它会在背后持续为你编纂专属的百科全书。
Knowledge Base 是让你从「读完就忘」毕业的、温柔的第二大脑。

■ 随时随地，轻松保存

・从 Safari 或任意 App 的共享面板，直接保存文章
・点击右上角的「+」，只需粘贴 URL 即可保存。文字・PDF・照片（文字识别）・语音（语音转文字）也能导入
・其他语言的文章会原样阅读，并以你选择的语言整理（只在需要时才先翻译）

保存立即完成。繁重的处理都在背后进行，不会让你等待。

■ AI 按主题为你梳理要点

AI 会跨越多篇文章，自动创建「主题（专属于你的 Wiki）」，并随着文章增加不断更新。
打开「知识」标签页，就能看到最近保存的内容和各主题的要点。
・最重要的要点，无需点击即可先看到
・每个主题按「定义 → 要点 → 新增的文章」的顺序，轻松读完
・文章较多的大主题，会拆分成更细的主题，像书架一样整齐
・相关主题会自动互相链接，让知识彼此串联
・每个要点都能一路追溯回原始文章
・尚未打开的文章会有一个不显眼的标记

■ 搜索与提问，「搜索」标签页一站搞定

「那篇文章到底写了什么来着？」直接在「搜索」标签页问 AI 就好。
・回答只依据你保存的文章生成
・点按引用编号，先预览出处，再跳转到原文章
・需要补充一般常识时，会明确标示
・用关键词查找文章和主题，也在同一个画面

■ 「我的山水」：越能想起，墨色越浓

你读过的每个主题，都会变成一座山。
App 会从已保存文章的要点中出3道小题。想起来了，山的墨色就会变浓，松树也会增多。

・每次3道题，约1分钟。作答后一定会显示原文章
・答错或隔很久没打开，山都不会变淡
・附带示例题目，保存文章之前就能玩
・可以把山水做成一张图片分享（由你选择哪些山显示名称）

■ AI 的错误，一句话就能更正

・在文章详情的「重新检视正文表达」中，用自然语言说出想修正的地方即可（例如：「Claude Code 被误认成了别的名字」）
・不需要的主题或标签，随时可以编辑、合并、隐藏
最终的主导权，永远握在你手中。

■ 隐私，是设计的核心

・AI 处理全部由 Apple Intelligence 在设备本机完成
・你保存的文章、主题和提问，绝不会发送给开发者或广告商
・首页会显示一个广告位。你的内容绝不会用于广告
・iCloud 同步仅使用你自己的私有数据库

■ 支持 7 种语言

日本語・English・简体中文・繁體中文・한국어・Español・Deutsch。界面显示，以及 AI 生成的摘要、主题和回答，都会使用你在设置中选择的语言。

■ 日式静谧美学

墨与和纸交织的配色，明朝体标题，青海波留白的呼吸感。每次打开，都是一次静谧优雅的阅读体验。

■ 使用环境（重要）

・AI 功能（主题自动生成・向 AI 提问・摘要・翻译・自动标签）需要支持 Apple Intelligence 的 iPhone
・请在「设置」中开启 Apple Intelligence 后使用
・即使 Apple Intelligence 不可用，你仍然可以保存、搜索、浏览文章与整理标签（无法使用的原因与解决方法会在 App 内告知）

现在，就让你 iPhone 内的 AI 全力发挥，把读过的一切变成「专属于你的知识」吧。
```
(実測 1549 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3 改进了山水图片的分享，也让反馈更方便。

・扫描分享的山水图片，即可打开 App Store 页面
・设置中新增“意见与反馈”，可以撰写评论、反馈问题或提出建议
・在使用告一段落时，App 偶尔会请你评分
```
(実測 121 / 上限 4000)

### 6. キーワード

```
笔记,书签,收藏,摘要,链接,网页,剪藏,知识管理,备忘录,学习,复习,测验,整理,离线,翻译,PDF,转文字,PKM,wiki,新闻,读书,阅读清单,资料,归纳,记忆,百科
```
(実測 87 / 上限 100)

---

## 繁體中文 (zh-Hant)

### 1. 名前

```
Knowledge Base：AI知識庫·稍後閱讀
```
(実測 25 / 上限 30)

### 2. サブタイトル

```
儲存文章自動摘要，打造第二大腦
```
(実測 15 / 上限 30)

### 3. プロモーションテキスト

```
儲存文章，AI 自動摘要並依主題整理。提問就能得到附出處的回答，再用3題小測驗想起讀過的內容。無需註冊，AI 全部在 iPhone 上執行。附帶範例，下載後馬上就能試。
```
(実測 84 / 上限 170)

### 4. 概要

```
只需儲存文章，AI 就會摘要重點，並依主題整理。
提問時，會根據你儲存的文章給出附出處的回答。再用3題小測驗，想起讀過的內容。
無需註冊帳號，AI 處理全部在 iPhone 上完成。
（AI 功能需要支援 Apple Intelligence 的 iPhone）

■ 讀過的知識，自動生長

只需儲存你感興趣的文章，剩下的交給 AI——它會在背後持續為你編纂專屬的百科全書。
Knowledge Base 是讓你從「讀完就忘」畢業的、溫柔的第二大腦。

■ 隨時隨地，輕鬆儲存

・從 Safari 或任何 App 的共享面板，直接儲存文章
・點擊右上角的「+」，只需貼上 URL 即可儲存。文字・PDF・照片（文字辨識）・語音（語音轉文字）也能匯入
・其他語言的文章會原樣閱讀，並以你選擇的語言整理（只在需要時才先翻譯）

儲存立即完成。繁重的處理都在背後進行，不會讓你等待。

■ AI 依主題為你梳理要點

AI 會跨越多篇文章，自動建立「主題（專屬於你的 Wiki）」，並隨著文章增加不斷更新。
開啟「知識」分頁，就能看到最近儲存的內容和各主題的要點。
・最重要的要點，不必點擊即可率先看到
・每個主題依「定義 → 要點 → 新增的文章」的順序，輕鬆讀完
・文章較多的大主題，會拆分成更細的主題，像書架一樣整齊
・相關主題會自動互相連結，讓知識彼此串連
・每個要點都能一路追溯回原始文章
・尚未開啟的文章會有一個不顯眼的標記

■ 搜尋與提問，「搜尋」分頁一站搞定

「那篇文章到底寫了什麼來著？」直接在「搜尋」分頁問 AI 就好。
・回答僅依據你儲存的文章產生
・點按引用編號，先預覽出處，再跳轉到原文章
・需要補充一般常識時，會明確標示
・用關鍵字查找文章和主題，也在同一個畫面

■ 「我的山水」：越能想起，墨色越濃

你讀過的每個主題，都會變成一座山。
App 會從已儲存文章的要點中出3題。想起來了，山的墨色就會變濃，松樹也會增加。

・每次3題，約1分鐘。作答後一定會顯示原文章
・答錯或隔很久沒打開，山都不會變淡
・附帶範例題目，儲存文章之前就能玩
・可以把山水做成一張圖片分享（由你選擇哪些山顯示名稱）

■ AI 的錯誤，一句話就能更正

・在文章詳情的「重新檢視正文表達」中，用自然語言說出想修正的地方即可（例如：「Claude Code 被誤認成了別的名字」）
・不需要的主題或標籤，隨時可以編輯、合併、隱藏
最終的主導權，永遠握在你手中。

■ 隱私，是設計的核心

・AI 處理全部由 Apple Intelligence 在裝置本機完成
・你儲存的文章、主題與提問，絕不會傳送給開發者或廣告商
・首頁會顯示一個廣告版位。你的內容絕不會用於廣告
・iCloud 同步僅使用你自己的私有資料庫

■ 支援 7 種語言

日本語・English・简体中文・繁體中文・한국어・Español・Deutsch。介面顯示，以及 AI 產生的摘要、主題和回答，都會使用你在設定中選擇的語言。

■ 日式靜謐美學

墨與和紙交織的色調，明朝體標題，青海波留白的呼吸感。每次開啟，都是一次靜謐優雅的閱讀體驗。

■ 使用環境（重要）

・AI 功能（主題自動產生・向 AI 提問・摘要・翻譯・自動標籤）需要支援 Apple Intelligence 的 iPhone
・請在「設定」中開啟 Apple Intelligence 後使用
・即使 Apple Intelligence 無法使用，你仍然可以儲存、搜尋、瀏覽文章與整理標籤（無法使用的原因與解決方法會在 App 內告知）

現在，就讓你 iPhone 內的 AI 全力發揮，把讀過的一切變成「專屬於你的知識」吧。
```
(実測 1546 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3 改善了山水圖片的分享，也讓回饋更方便。

・掃描分享的山水圖片，即可開啟 App Store 頁面
・設定中新增「意見與回饋」，可以撰寫評論、回報問題或提出建議
・在使用告一段落時，App 偶爾會請你評分
```
(実測 121 / 上限 4000)

### 6. キーワード

```
筆記,書籤,收藏,總結,連結,網頁,剪藏,知識管理,備忘錄,學習,複習,測驗,整理,離線,翻譯,PDF,逐字稿,PKM,wiki,新聞,讀書,閱讀清單,資料,重點,記憶,百科
```
(実測 87 / 上限 100)

---

## 한국어 (ko)

### 1. 名前

```
Knowledge Base: 나중에 읽기 AI 요약
```
(実測 28 / 上限 30)

### 2. サブタイトル

```
기사 저장·자동 정리, 퀴즈로 복습
```
(実測 19 / 上限 30)

### 3. プロモーションテキスト

```
기사를 저장하면 AI가 요약하고 주제별로 정리합니다. 질문하면 출처와 함께 답하고, 3문제 퀴즈로 읽은 내용을 떠올릴 수 있습니다. 가입 불필요, AI는 모두 iPhone 안에서 실행됩니다.
```
(実測 106 / 上限 170)

### 4. 概要

```
기사를 저장하기만 하면 AI가 요점을 요약하고 주제별로 정리합니다.
질문하면 저장한 기사를 바탕으로 출처와 함께 답합니다. 3문제 퀴즈로 읽은 내용을 떠올려 보세요.
계정 가입은 필요 없습니다. AI 처리는 모두 iPhone 안에서 이루어집니다.
(AI 기능에는 Apple Intelligence를 지원하는 iPhone이 필요합니다)

■ 읽은 지식이, 저절로 자랍니다

관심 있는 기사를 저장하기만 하면 됩니다. 나머지는 AI가 뒤에서 당신만의 백과사전을 계속 편집합니다.
Knowledge Base는 「읽고 잊어버리는 습관」을 졸업하게 해주는, 다정한 제2의 뇌입니다.

■ 어디서든, 한 번의 동작으로 저장

・Safari나 다른 앱의 공유 시트에서 기사를 그대로 저장
・오른쪽 위의 +를 눌러 URL을 붙여넣기만 하면 저장됩니다. 텍스트・PDF・사진(문자 인식)・음성(텍스트 변환)도 가져올 수 있습니다
・다른 언어로 된 기사는 그대로 읽어 선택한 언어로 정리합니다(필요할 때만 먼저 번역)

저장은 즉시 완료됩니다. 무거운 처리는 모두 뒤에서 진행되므로 기다릴 필요가 없습니다.

■ AI가 주제별로 요점을 정리합니다

여러 기사를 아울러, AI가 「주제(당신만의 Wiki)」를 자동으로 만들고 기사가 늘어날 때마다 업데이트합니다.
「지식」탭을 열면 최근 저장한 글과 주제별 요점이 나열되어 있습니다.
・가장 중요한 포인트는 탭하지 않아도 먼저 읽을 수 있습니다
・주제는 「정의 → 요점 → 새로 늘어난 기사」 순서로 술술 읽힙니다
・기사가 많이 쌓인 큰 주제는 더 세부적인 주제로 나누어 책장처럼 정돈합니다
・관련 주제끼리 자동으로 연결되어 지식이 이어집니다
・모든 요점은 반드시 원본 기사로 거슬러 올라가 확인할 수 있습니다
・아직 열지 않은 기사에는 은은한 표시가 붙습니다

■ 찾기도, 묻기도, 「검색」탭 하나로

「그 기사에 뭐라고 쓰여 있었더라?」는 「검색」탭에서 AI에게 물어보세요.
・답변은 당신이 저장한 기사만을 근거로 생성됩니다
・인용 번호를 탭하면 먼저 출처를 미리 보고, 그대로 원본 기사로 이동합니다
・일반 지식으로 보충할 때는 명확히 표시됩니다
・키워드로 기사와 주제를 찾는 것도 같은 화면에서 할 수 있습니다

■ ‘나의 산수화’ — 떠올릴수록 짙어집니다

읽은 주제가 하나하나의 산이 됩니다.
저장한 기사의 요점에서 3문제가 만들어지고, 떠올리면 산의 먹빛이 짙어지며 소나무가 늘어납니다.

・한 번에 3문제, 약 1분. 답한 뒤에는 항상 원래 기사를 보여 줍니다
・틀리거나 오래 열지 않아도 산은 옅어지지 않습니다
・예시 문제가 있어 기사를 저장하기 전에도 바로 즐길 수 있습니다
・완성한 산수화를 그림 한 장으로 공유할 수 있습니다(이름을 넣을 산은 직접 선택)

■ AI의 실수는 한마디로 고칠 수 있습니다

・기사 상세 화면의 「본문 표현 검토」에서 고치고 싶은 점을 말로 전하기만 하면 됩니다(예: 「Claude Code를 다른 이름으로 잘못 인식했어요」)
・필요 없는 주제나 태그는 언제든 편집・통합・숨기기가 가능합니다
최종 결정권은 언제나 당신에게 있습니다.

■ 프라이버시는 설계의 중심입니다

・AI 처리는 모두 Apple Intelligence를 통해 기기 안에서 완결됩니다
・저장한 기사, 주제, 질문을 개발자나 광고 회사에 보내지 않습니다
・홈 화면에 광고가 하나 표시됩니다. 저장한 내용은 광고에 사용되지 않습니다
・iCloud 동기화는 당신의 개인 데이터베이스만 사용합니다

■ 7개 언어 지원

日本語・English・简体中文・繁體中文・한국어・Español・Deutsch. 화면 표시는 물론 AI가 만드는 요약・주제・답변도 설정에서 선택한 언어로 제공됩니다.

■ 일본풍의 고요한 아름다움

먹빛과 화지가 어우러진 색감, 명조체 표제, 세이가이하 문양이 만들어내는 여백의 호흡. 열 때마다 고요하고 우아한 독서 경험을 선사합니다.

■ 사용 환경(중요)

・AI 기능(주제 자동 생성・AI에게 질문・요약・번역・자동 태그)에는 Apple Intelligence를 지원하는 iPhone이 필요합니다
・「설정」에서 Apple Intelligence를 켠 후 이용해 주세요
・Apple Intelligence를 사용할 수 없는 환경에서도 기사 저장・검색・열람・태그 정리는 이용하실 수 있습니다(사용할 수 없는 이유와 해결 방법은 앱 안에서 안내합니다)

이제, 당신의 iPhone에 담긴 AI를 최대한 활용해 읽은 모든 것을 「나만의 지식」으로 바꿔보세요.
```
(実測 2190 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3에서는 산수화 공유와 의견 보내기가 더 편해졌습니다.

・공유한 산수화 그림을 스캔하면 App Store 페이지가 열립니다
・설정에 '의견 및 후기'를 추가했습니다. 리뷰 작성, 버그 신고, 요청을 바로 할 수 있습니다
・사용이 일단락되는 순간에 가끔 평가를 부탁드릴 수 있습니다
```
(実測 174 / 上限 4000)

### 6. キーワード

```
세컨드브레인,북마크,링크,스크랩,노트,메모,지식관리,웹,뉴스,PDF,번역,받아쓰기,학습,공부,독서,오프라인,위키,PKM,리딩리스트,정보,클리핑,즐겨찾기,기록
```
(実測 87 / 上限 100)

---

## Español (es)

### 1. 名前

```
Knowledge Base: Leer Más Tarde
```
(実測 30 / 上限 30)

### 2. サブタイトル

```
Resume artículos con IA y quiz
```
(実測 30 / 上限 30)

### 3. プロモーションテキスト

```
Guarda un artículo y la IA lo resume por temas. Pregunta y responde con fuentes. Recuérdalo con 3 preguntas. Sin cuenta: la IA funciona en tu iPhone.
```
(実測 149 / 上限 170)

### 4. 概要

```
Guarda un artículo y la IA resume lo esencial por temas.
Pregunta y te responde con fuentes. Recuérdalo con 3 preguntas.
Sin cuenta. La IA funciona en tu iPhone (requiere Apple Intelligence).

■ El conocimiento que lees crece por sí solo

Basta con guardar los artículos que te interesan. El resto se lo dejas a la IA, que teje en segundo plano tu propia enciclopedia.
Knowledge Base es el segundo cerebro que te ayuda a dejar de «leer y olvidar».

■ Guarda desde cualquier lugar, en un solo paso

・Guarda artículos directamente desde Safari o la hoja de compartir de cualquier app
・Toca + en la esquina superior derecha y pega una URL para guardarla. También puedes añadir texto, PDF, fotos (reconocimiento de texto) y audio (transcripción)
・Los artículos en otros idiomas se leen tal cual y se organizan en el idioma que elijas (solo se traducen antes cuando hace falta)

Guardar es instantáneo. El trabajo pesado ocurre en segundo plano, así que nunca tienes que esperar.

■ La IA organiza los puntos clave por tema

La IA crea automáticamente «temas» (tu propia wiki) a partir de varios artículos y los actualiza a medida que guardas más.
Abre la pestaña Conocimiento para ver lo que guardaste recientemente y los puntos clave de cada tema.
・Los puntos más importantes aparecen primero, sin necesidad de tocar nada
・Cada tema se lee en orden: definición, puntos clave y artículos nuevos desde la última vez
・Los temas grandes con muchos artículos se dividen en temas más detallados, como una estantería
・Los temas relacionados se enlazan automáticamente, conectando tu conocimiento
・Cada punto clave siempre puede rastrearse hasta el artículo original
・Los artículos que aún no has abierto llevan una marca discreta

■ Buscar y preguntar, en la pestaña Buscar

«¿Qué decía exactamente ese artículo?» Pregúntaselo a la IA desde la pestaña Buscar.
・Las respuestas se generan solo a partir de los artículos que has guardado
・Toca el número de cita para ver primero una vista previa de la fuente y luego abrir el artículo original
・Cuando se usa conocimiento general para completar la respuesta, se indica claramente
・La búsqueda por palabras clave de artículos y temas está en la misma pantalla

■ Mi paisaje de tinta

Cada tema que lees es una montaña. Responde 3 preguntas sacadas de tus artículos: si recuerdas, gana tinta y pinos.

・Un minuto, y siempre ves el artículo original
・Las montañas nunca se desvanecen
・Incluye preguntas de ejemplo
・Comparte tu paisaje como imagen; tú eliges qué nombres aparecen

■ Corrige los errores de la IA con una frase

・Toca «Revisar la redacción del artículo» en la página de detalle y describe el cambio en lenguaje natural (p. ej.: «Claude Code se reconoce mal como otro nombre»)
・Los temas o etiquetas que no necesites se pueden editar, combinar u ocultar en cualquier momento
El control final siempre está en tus manos.

■ La privacidad, en el centro del diseño

・Todo el procesamiento de IA ocurre en el dispositivo gracias a Apple Intelligence
・Tus artículos, temas y preguntas nunca se envían al desarrollador ni a anunciantes
・Hay un anuncio en la pantalla de inicio. Tu contenido nunca se usa para publicidad
・La sincronización con iCloud usa solo tu base de datos privada

■ 7 idiomas

Español, 日本語, 简体中文, 繁體中文, English, 한국어 y Deutsch. La interfaz y todo lo que escribe la IA (resúmenes, temas y respuestas) siguen el idioma que elijas en Ajustes.

■ Requisitos (importante)

・Las funciones de IA (temas automáticos, preguntas a la IA, resúmenes, traducción, etiquetado automático) requieren un iPhone compatible con Apple Intelligence
・Activa Apple Intelligence en Ajustes antes de usarlas
・Aunque Apple Intelligence no esté disponible, puedes seguir guardando, buscando, explorando artículos y organizando etiquetas (la app te explica por qué no está disponible y cómo solucionarlo)

Ahora, aprovecha al máximo la IA de tu iPhone y convierte todo lo que lees en un conocimiento verdaderamente tuyo.
```
(実測 3952 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3 mejora los paisajes compartidos y facilita enviarnos comentarios.

・Al escanear la imagen de tu paisaje de tinta se abre la página del App Store
・Nueva sección Comentarios en Ajustes: escribe una reseña, avisa de un error o propón una idea
・De vez en cuando, la app puede pedirte una valoración en una pausa natural
```
(実測 334 / 上限 4000)

### 6. キーワード

```
segundo,cerebro,guardar,marcadores,enlaces,web,notas,lector,resumen,resumir,pdf,wiki,pkm,offline
```
(実測 96 / 上限 100)

---

## Deutsch (de)

### 1. 名前

```
Knowledge Base: Später lesen
```
(実測 28 / 上限 30)

### 2. サブタイトル

```
Artikel mit KI zusammenfassen
```
(実測 29 / 上限 30)

### 3. プロモーションテキスト

```
Artikel sichern, die KI fasst sie nach Themen zusammen. Fragen Sie nach und erhalten Sie Antworten mit Quellen. Ohne Konto, die KI läuft auf Ihrem iPhone.
```
(実測 154 / 上限 170)

### 4. 概要

```
Artikel sichern, und die KI fasst das Wichtigste nach Themen zusammen.
Fragen Sie nach: Antworten kommen mit Quellen. 3 Fragen helfen beim Erinnern.
Ohne Konto. Die KI läuft auf Ihrem iPhone (Apple Intelligence nötig).

■ Wissen, das von selbst wächst

Sichern Sie einfach die Artikel, die Sie interessieren. Den Rest übernimmt die KI und webt sie im Hintergrund zu Ihrer eigenen Enzyklopädie zusammen.
Knowledge Base ist das sanfte zweite Gehirn, das Ihnen hilft, dem „Lesen und Vergessen" zu entkommen.

■ Von überall sichern, in einem Schritt

・Sichern Sie Artikel direkt aus Safari oder dem Teilen-Menü jeder App
・Tippen Sie oben rechts auf das Plus und fügen Sie einfach eine URL ein, um sie zu sichern. Auch Text, PDFs, Fotos (Texterkennung) und Audio (Transkription) lassen sich hinzufügen
・Artikel in anderen Sprachen werden unverändert gelesen und in Ihrer gewählten Sprache organisiert (nur bei Bedarf zuerst übersetzt)

Das Sichern ist sofort abgeschlossen. Die aufwendige Verarbeitung läuft im Hintergrund, sodass Sie nie warten müssen.

■ Die KI ordnet Kernpunkte nach Thema

Die KI erstellt automatisch „Themen" (Ihr persönliches Wiki) über mehrere Artikel hinweg und aktualisiert sie, sobald Sie mehr sichern.
Öffnen Sie den Tab Wissen, um zuletzt Gesichertes und die Kernpunkte jedes Themas zu sehen.
・Die wichtigsten Punkte erscheinen zuerst, ganz ohne Tippen
・Jedes Thema liest sich der Reihe nach: Definition, Kernpunkte, dann neu hinzugekommene Artikel
・Große Themen mit vielen Artikeln werden in Detailthemen aufgeteilt, wie in einem Bücherregal
・Verwandte Themen verknüpfen sich automatisch, sodass Ihr Wissen zusammenwächst
・Jeder Kernpunkt lässt sich stets bis zum Originalartikel zurückverfolgen
・Artikel, die Sie noch nicht geöffnet haben, tragen eine dezente Markierung

■ Suchen und Fragen im Tab Suche

„Was stand noch mal in diesem Artikel?" Fragen Sie einfach im Tab Suche die KI.
・Antworten entstehen ausschließlich aus Ihren gesicherten Artikeln
・Tippen Sie auf eine Zitatnummer, um zuerst die Quelle in der Vorschau zu sehen und dann den Originalartikel zu öffnen
・Wird zur Ergänzung Allgemeinwissen verwendet, wird das klar gekennzeichnet
・Die Stichwortsuche nach Artikeln und Themen finden Sie auf demselben Bildschirm

■ Meine Tuschelandschaft

Jedes Thema wird ein Berg. 3 Fragen aus Ihren Artikeln: Was Sie erinnern, wird kräftiger.

・Etwa eine Minute, immer mit Quelle
・Berge verblassen nie
・Mit Beispielfragen
・Als Bild teilbar

■ KI-Fehler mit einem Satz korrigieren

・Tippen Sie auf der Artikeldetailseite auf „Formulierung des Artikels überprüfen" und beschreiben Sie die Korrektur in einfachen Worten (z. B. „Claude Code wird fälschlicherweise als anderer Name erkannt")
・Unnötige Themen oder Tags können Sie jederzeit bearbeiten, zusammenführen oder ausblenden
Die letzte Entscheidung liegt immer bei Ihnen.

■ Datenschutz im Zentrum des Designs

・Die gesamte KI-Verarbeitung läuft vollständig auf dem Gerät über Apple Intelligence
・Eine Anzeige auf dem Startbildschirm. Ihre Inhalte werden nie weitergegeben oder für Werbung genutzt
・Die iCloud-Synchronisierung nutzt ausschließlich Ihre private Datenbank

■ 7 Sprachen

Deutsch, 日本語, 简体中文, 繁體中文, English, 한국어 und Español. Die Oberfläche und alles, was die KI schreibt – Zusammenfassungen, Themen und Antworten – folgen der Sprache, die Sie in den Einstellungen wählen.

■ Voraussetzungen (wichtig)

・Die KI-Funktionen (automatische Themen, Fragen an die KI, Zusammenfassungen, Übersetzung, automatische Tags) benötigen ein iPhone mit Apple-Intelligence-Unterstützung
・Bitte aktivieren Sie Apple Intelligence in den Einstellungen, bevor Sie diese Funktionen nutzen
・Auch ohne Apple Intelligence können Sie weiterhin Artikel sichern, suchen, durchsuchen und Tags organisieren (die App erklärt, warum die KI nicht verfügbar ist und wie Sie das beheben)

Nutzen Sie jetzt die KI Ihres iPhones voll aus und verwandeln Sie alles, was Sie lesen, in Wissen, das wirklich Ihnen gehört.
```
(実測 3974 / 上限 4000)

### 5. このバージョンの最新情報

```
Knowledge Base 2.3 verbessert geteilte Landschaften und macht Feedback einfacher.

・Geteilte Bilder Ihrer Tuschelandschaft öffnen beim Scannen die Seite im App Store
・Neuer Bereich „Feedback“ in den Einstellungen: Rezension schreiben, Fehler melden oder Ideen vorschlagen
・Gelegentlich bittet die App an einer passenden Stelle um eine Bewertung
```
(実測 344 / 上限 4000)

### 6. キーワード

```
zweites,gehirn,lesezeichen,merken,links,web,notizen,quiz,wiki,pkm,offline,pdf,lernen,leseliste
```
(実測 94 / 上限 100)

---

