#!/usr/bin/env python3
# App Store スクリーンショット v3 (1320x2868 / 6.9", 多言語対応)
#
# v2 ブラッシュアップ (Apple 公式スクショのベストプラクティス反映):
#   1. 端末下端ブリード — 端末を +18% 大型化し下端で切る (UI を大きく、死に余白を消す)
#   2. 見出しキーワードだけ藍色 #3A4A63 (朱書きのような品のある強調、サムネイルで埋もれない)
#   3. コールアウトチップ 1 枚 1 つ (見どころを 0.5 秒で伝える)
#   4. 見出しベースライン全 5 枚固定 / 1 枚 1 メッセージ / 柔らかい大影 + 薄ベゼル
#
# v3 多言語対応 (App Store v1.1、docs/app-store/RELEASE-MATERIALS.md §1-J と対応):
#   - LOCALES 分のキャプション (CAPTIONS) を持ち、ロケールごとに HTML / 出力先を分ける
#   - 元画像は ScreenShot/<locale>/<同名ファイル> を優先、なければ ScreenShot/<同名ファイル> (ja 実機) に
#     フォールバックする。→ zh/en の実機スクショが無い環境でも、ja 画像 + 各言語キャプションで
#     プレビュー生成ができる (キャプション先行レビュー用)。実機を差し替えたら再実行するだけで反映される。
#   - 出力先は HTML: <locale>/*.html、PNG: output/<locale>/*.png (旧: 直下 *.html / output/ フラット構成
#     から明確に移行。旧パスの互換維持はしない。詳細は README.md 参照)
#
# v1.1 追加ロケール (docs/app-store/RELEASE-MATERIALS.md §1-K と対応): ko / es / de の 3 ロケールを追加し、
# 計 7 ロケール (ja / zh-Hans / zh-Hant / en / ko / es / de) を生成する。CAPTIONS にセットを追加するだけの
# 拡張で、SLIDE_LAYOUT・出力構造・フォールバック仕様は変更していない。
#
# 記法: 見出しの "|" = 改行、《...》 = 藍色アクセント。
# 生成後にヘッドレス Chrome で PNG 化する (README 参照)。

import os
import re
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
SCREENSHOT_DIR = os.path.join(HERE, "..")  # ScreenShot/

# 生成するロケール (App Store Connect のロケールコードに合わせる)
LOCALES = ["ja", "zh-Hans", "zh-Hant", "en", "ko", "es", "de", "fr", "it", "pt-BR"]

# レイアウト共通設定 (ロケール非依存): (出力名, 既定の元画像ファイル名, チップ側 left/right, チップ top px)
# 元画像はロケールごとに ScreenShot/<locale>/<ファイル名> を優先探索し、無ければこのファイル名で
# ScreenShot/ 直下 (ja 実機) にフォールバックする。
SLIDE_LAYOUT = [
    ("01-wiki", "wiki page.PNG", "right", 2160),
    ("02-chat", "AI Chat.PNG", "right", 2150),
    ("03-sansui", "knowledge base.PNG", "right", 1010),
    ("04-quiz", "sansui quiz.PNG", "right", 1490),
    ("05-save", "content page.PNG", "right", 1310),
    ("06-library", "library.PNG", "right", 1370),
]

# ロケール別キャプション。SLIDE_LAYOUT と同じ順序 6 件、各 (見出し, サブ, チップ文言)。
# 《》の位置は言語ごとに自然な語順に置いてある (docs/app-store/RELEASE-MATERIALS.md §1-J の
# ASO コピーに合わせた訳語・用語統一済み)。
# 検索結果の小さい表示でも読めるよう、見出しは 1 行に収まる最大の大きさにする。
HEADLINE_PX = {"ja": 104, "zh-Hans": 112, "zh-Hant": 112, "en": 92, "ko": 100, "es": 84, "de": 84, "fr": 84, "it": 84, "pt-BR": 84}

CAPTIONS = {
    "ja": [
        ("保存した記事を、|AIが《要約》。", "要点を、トピックごとに1ページへ", "出典つき"),
        ("読んだ記事のことを、|AIに《聞ける》。", "保存した記事をもとに、出典つきで回答", "出典つきの回答"),
        ("読んだことが、|《山》になる。", "思い出すほど、墨が濃くなる", "わたしの山水"),
        ("3問、1分。|《遊んで》思い出す。", "保存した記事の要点からクイズに", "間違えても減らない"),
        ("「あとで読む」を、|《2タップ》で保存。", "URL・写真・PDF・音声も", "共有からすぐ"),
        ("分野もタグも、|AIが《自動》で整理。", "保存するほど、見つけやすくなる", "自動で分類"),
    ],
    "zh-Hans": [
        ("保存的文章，|AI 帮你《总结》。", "要点按主题汇成一页", "附出处"),
        ("读过的内容，|直接《问 AI》。", "根据你保存的文章，附出处回答", "附出处回答"),
        ("读过的内容，|变成一座《山》。", "越能想起，墨色越浓", "我的山水"),
        ("3道题，1分钟。|《边玩》边想起。", "用你保存的文章要点出题", "答错也不会变淡"),
        ("稍后阅读，|《两步》保存。", "URL・照片・PDF・语音都行", "分享即可保存"),
        ("类别与标签，|AI《自动》整理。", "保存越多，越容易找到", "自动分类"),
    ],
    "zh-Hant": [
        ("儲存的文章，|AI 幫你《摘要》。", "要點依主題彙整成一頁", "附出處"),
        ("讀過的內容，|直接《問 AI》。", "根據你儲存的文章，附出處回答", "附出處回答"),
        ("讀過的內容，|變成一座《山》。", "越能想起，墨色越濃", "我的山水"),
        ("3題，1分鐘。|《邊玩》邊想起。", "用你儲存的文章要點出題", "答錯也不會變淡"),
        ("稍後閱讀，|《兩步》儲存。", "URL・照片・PDF・語音都行", "分享即可儲存"),
        ("類別與標籤，|AI《自動》整理。", "儲存越多，越容易找到", "自動分類"),
    ],
    "en": [
        ("Saved articles,|《summarized》 by AI.", "Key points by topic, on one page", "With sources"),
        ("《Ask AI》 about|what you've read.", "Answers from your saved articles, with sources", "Answers with sources"),
        ("What you read|becomes a 《mountain》.", "The more you recall, the deeper the ink", "My Ink Landscape"),
        ("3 questions. 1 minute.|Remember by 《playing》.", "Quizzes made from your saved articles", "Mistakes cost nothing"),
        ("Read it later.|Save in 《2 taps》.", "URL, photo, PDF, or audio", "Straight from Share Sheet"),
        ("Categories and tags,|organized 《automatically》.", "The more you save, the easier to find", "Auto-classified"),
    ],
    # v1.1 追加ロケール (docs/app-store/RELEASE-MATERIALS.md §1-K 対応)。用語は各言語の
    # Localizable.xcstrings 実訳と統一 (한국어「지식/개념 페이지/수정」、español「Conocimiento/
    # página de concepto/Corregir」、Deutsch「Wissen/Konzeptseite/Korrigieren」)。de は §1-K の
    # 方針どおりストアコピーのみ Sie 調 (アプリ内 UI は du 調のまま)。
    "ko": [
        ("저장한 기사를|AI가 《요약》.", "요점을 주제별로 한 페이지에", "출처 표시"),
        ("읽은 내용을|《AI에게》 질문.", "저장한 기사를 바탕으로 출처와 함께 답변", "출처 있는 답변"),
        ("읽은 것이|《산》이 됩니다.", "떠올릴수록 먹빛이 짙어집니다", "나의 산수화"),
        ("3문제, 1분.|《놀면서》 떠올리기.", "저장한 기사의 요점이 퀴즈로", "틀려도 옅어지지 않아요"),
        ("나중에 읽을 글,|《두 번의 탭》으로 저장.", "URL・사진・PDF・음성도", "공유에서 바로"),
        ("분야도 태그도|AI가 《자동으로》 정리.", "저장할수록 찾기 쉬워집니다", "자동 분류"),
    ],
    "es": [
        ("La IA 《resume》|tus artículos.", "Lo esencial por tema, en una página", "Con fuentes"),
        ("《Pregunta a la IA》|sobre lo que leíste.", "Responde con tus artículos y sus fuentes", "Respuestas con fuentes"),
        ("Lo que lees se|convierte en 《montaña》.", "Cuanto más recuerdas, más intensa la tinta", "Mi paisaje de tinta"),
        ("3 preguntas, 1 minuto.|Recuerda 《jugando》.", "Preguntas sacadas de tus artículos", "Fallar no resta nada"),
        ("Léelo más tarde:|guarda en 《2 toques》.", "URL, foto, PDF o audio", "Directo desde Compartir"),
        ("Categorías y etiquetas,|organizadas 《solas》.", "Cuanto más guardas, más fácil de encontrar", "Clasificación automática"),
    ],
    "de": [
        ("Die KI 《fasst》|Artikel 《zusammen》.", "Das Wichtigste je Thema auf einer Seite", "Mit Quellen"),
        ("《Fragen Sie die KI》|zu Ihren Artikeln.", "Antworten aus Ihren Artikeln, mit Quellen", "Antworten mit Quellen"),
        ("Was Sie lesen,|wird zum 《Berg》.", "Erinnern macht die Tusche kräftiger", "Meine Tuschelandschaft"),
        ("3 Fragen, 1 Minute.|《Spielend》 erinnern.", "Fragen aus Ihren gesicherten Artikeln", "Fehler kosten nichts"),
        ("Später lesen:|mit 《2 Tipps》 sichern.", "URL, Foto, PDF oder Audio", "Direkt aus dem Teilen-Menü"),
        ("Kategorien und Tags,|《automatisch》 organisiert.", "Je mehr Sie sichern, desto leichter zu finden", "Automatisch sortiert"),
    ],
    # v2.4 追加ロケール。es-MX (メキシコ) は es の画像をそのまま使う。
    "fr": [
        ("L'IA 《résume》|vos articles.", "L'essentiel par sujet, sur une page", "Avec les sources"),
        ("《Interrogez l'IA》|sur vos lectures.", "Des réponses tirées de vos articles, sources à l'appui", "Réponses sourcées"),
        ("Vos lectures|deviennent 《montagne》.", "Plus vous vous souvenez, plus l'encre est intense", "Mon paysage à l'encre"),
        ("3 questions, 1 minute.|Retenir en 《jouant》.", "Des questions tirées de vos articles", "Une erreur n'enlève rien"),
        ("À lire plus tard :|enregistré en 《2 gestes》.", "URL, photo, PDF ou audio", "Depuis Partager"),
        ("Catégories et tags,|classés 《tout seuls》.", "Plus vous enregistrez, plus c'est facile à retrouver", "Classement automatique"),
    ],
    "it": [
        ("L'IA 《riassume》|i tuoi articoli.", "I punti chiave per argomento, in una pagina", "Con le fonti"),
        ("《Chiedi all'IA》|ciò che hai letto.", "Risposte dai tuoi articoli, con le fonti", "Risposte con fonti"),
        ("Quello che leggi|diventa 《montagna》.", "Più ricordi, più l'inchiostro è intenso", "Il mio paesaggio"),
        ("3 domande, 1 minuto.|Ricorda 《giocando》.", "Domande tratte dai tuoi articoli", "Sbagliare non toglie nulla"),
        ("Leggi più tardi:|salva in 《2 tocchi》.", "URL, foto, PDF o audio", "Direttamente da Condividi"),
        ("Categorie e tag,|in ordine 《da soli》.", "Più salvi, più è facile ritrovare", "Classificazione automatica"),
    ],
    "pt-BR": [
        ("A IA 《resume》|seus artigos.", "O essencial por tópico, em uma página", "Com fontes"),
        ("《Pergunte à IA》|sobre o que você leu.", "Respostas dos seus artigos, com fontes", "Respostas com fontes"),
        ("O que você lê|vira 《montanha》.", "Quanto mais você lembra, mais forte a tinta", "Minha paisagem"),
        ("3 perguntas, 1 minuto.|Lembre 《jogando》.", "Perguntas tiradas dos seus artigos", "Errar não tira nada"),
        ("Leia mais tarde:|salve em 《2 toques》.", "URL, foto, PDF ou áudio", "Direto do Compartilhar"),
        ("Categorias e tags,|organizadas 《sozinhas》.", "Quanto mais você salva, mais fácil de achar", "Classificação automática"),
    ],
}

# 出力サイズ (suffix, 幅, 高さ)。基準デザインは 1320x2868、他サイズは精密スケールで生成。
SIZES = [
    ("", 1320, 2868),          # 6.9" (iPhone 17 Pro Max 等)
    ("-65", 1242, 2688),       # 6.5" (1242x2688 スロット)
    ("-63", 1206, 2622),       # 6.3" (iPhone 17 Pro / 16 Pro、v2.0 で追加)
    ("-61", 1179, 2556),       # 6.1" (iPhone 15 / 16 等、v2.0 で追加)
]

TEMPLATE = """<!DOCTYPE html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<title>{name}</title>
<style>
  * {{ margin:0; padding:0; box-sizing:border-box; }}
  html, body {{ background:#c9c3b6; }}
  /* 基準デザイン = 1320x2868。他サイズは .slide を transform scale して等倍出力。 */
  .slide {{
    position:relative;
    width:1320px; height:2868px;
    {slide_scale}
    background:#F4EFE6;               /* 和紙 washiBackground */
    overflow:hidden;
    font-family:"Hiragino Sans","Noto Sans JP",sans-serif;
  }}
  /* ===== 上帯 (キャプション) — 見出しベースラインは全 5 枚で固定 ===== */
  .band {{
    position:absolute; top:0; left:0; right:0; height:560px;
    padding:92px 84px 0 84px;
  }}
  .headline {{
    font-family:"Hiragino Mincho ProN","YuMincho","Noto Serif JP",serif;
    font-weight:700;
    color:#1C1B19;                    /* 墨 sumiInk */
    font-size:{headline_px}px; line-height:1.26;
    letter-spacing:0.005em;
  }}
  .headline .accent {{ color:#3A4A63; }}   /* 藍アクセント (キーワードのみ) */
  .sub {{
    margin-top:28px;
    font-weight:500;
    color:#57524A;                    /* 墨中間 sumiMid */
    font-size:46px; line-height:1.35;
  }}
  .hairline {{
    position:absolute; left:96px; right:96px; bottom:0;
    height:2px; background:#D9D2C4;    /* 墨罫 sumiRule */
  }}
  /* ===== 青海波 (下端・低透明、端末の左右コーナーに覗く) ===== */
  .seigaiha {{
    position:absolute; left:0; right:0; bottom:0; height:170px;
    opacity:0.09; pointer-events:none;
    background-image:
      radial-gradient(circle at 44px 44px, transparent 32px, #3A4A63 33px 35px, transparent 36px),
      radial-gradient(circle at 44px 44px, transparent 20px, #3A4A63 21px 23px, transparent 24px);
    background-size:88px 48px;
  }}
  /* ===== 端末 (下端ブリード = Apple 公式の定番構図) ===== */
  .device {{
    position:absolute; top:700px; left:50%;
    transform:translateX(-50%);
    width:1100px;                      /* v1 928px → +18% 大型化 */
    background:#1C1B19;
    border-radius:88px 88px 0 0;       /* 下端は画面外 → 角丸不要 */
    padding:12px 12px 0 12px;          /* 薄ベゼル */
    box-shadow:0 30px 80px rgba(28,27,25,0.18), 0 8px 20px rgba(28,27,25,0.08);
  }}
  .device .screen {{
    display:block; width:100%; height:auto;
    border-radius:76px 76px 0 0;
  }}
  /* ===== コールアウトチップ (1 枚に 1 つだけ) ===== */
  .chip {{
    position:absolute; z-index:10;
    display:flex; align-items:center; gap:16px;
    background:#FCFAF5;
    border:2px solid #E3DCCB;
    border-radius:999px;
    padding:20px 36px;
    font-weight:600; font-size:38px; color:#1C1B19;
    box-shadow:0 14px 38px rgba(28,27,25,0.16);
    white-space:nowrap;
  }}
  .chip::before {{
    content:""; width:16px; height:16px; border-radius:50%;
    background:#3A4A63; flex:none;
  }}
  .chip-right {{ right:44px; }}
  .chip-left  {{ left:44px; }}
</style>
</head>
<body>
  <div class="slide" id="slide">
    <div class="band">
      <div class="headline">{headline}</div>
      <div class="sub">{sub}</div>
      <div class="hairline"></div>
    </div>
    <div class="seigaiha"></div>
    <div class="device">
      <img class="screen" src="{img}" alt="">
    </div>
    <div class="chip chip-{chip_side}" style="top:{chip_top}px">{chip}</div>
  </div>
</body>
</html>
"""


def render_headline(text: str) -> str:
    """《...》 → 藍アクセント span、| → 改行。"""
    text = re.sub(r"《(.+?)》", r'<span class="accent">\1</span>', text)
    return text.replace("|", "<br>")


def resolve_image(locale: str, img_file: str):
    """ロケール別の実機画像 (ScreenShot/<locale>/<img_file>) があれば優先、
    無ければ ScreenShot/<img_file> (ja 実機、既定フォールバック) を使う。
    どちらも無ければ None (未撮影スライドはスキップ)。
    戻り値は (絶対パス, HTML からの相対 src) のタプル。
    """
    locale_path = os.path.join(SCREENSHOT_DIR, locale, img_file)
    if os.path.exists(locale_path):
        return locale_path, "../../%s/%s" % (urllib.parse.quote(locale), urllib.parse.quote(img_file))
    default_path = os.path.join(SCREENSHOT_DIR, img_file)
    if os.path.exists(default_path):
        return default_path, "../../" + urllib.parse.quote(img_file)
    return None, None


def build_locale(locale: str):
    out_dir = os.path.join(HERE, locale)
    os.makedirs(out_dir, exist_ok=True)
    captions = CAPTIONS[locale]
    written = []
    for (name, default_img, chip_side, chip_top), (headline, sub, chip) in zip(SLIDE_LAYOUT, captions):
        abs_img, img_rel = resolve_image(locale, default_img)
        if abs_img is None:
            print("skip  [%s] %s — 元画像なし: ScreenShot/%s or ScreenShot/%s/%s (撮影後に再実行)"
                  % (locale, name, default_img, locale, default_img))
            continue
        for suffix, w, h in SIZES:
            if suffix == "":
                slide_scale = ""
            else:
                sx = w / 1320.0
                sy = h / 2868.0
                slide_scale = "transform:scale(%.6f,%.6f); transform-origin:0 0;" % (sx, sy)
            html = TEMPLATE.format(
                lang=locale,
                name=name + suffix,
                slide_scale=slide_scale,
                headline_px=HEADLINE_PX[locale],
                headline=render_headline(headline),
                sub=sub,
                img=img_rel,
                chip=chip,
                chip_side=chip_side,
                chip_top=chip_top,
            )
            out = os.path.join(out_dir, name + suffix + ".html")
            with open(out, "w", encoding="utf-8") as f:
                f.write(html)
            print("wrote", out)
        written.append((name, headline))

    # ロケール別 index
    links = "\n".join(
        '<li><a href="{n}.html">{n} — {h}</a></li>'.format(n=n, h=re.sub(r"[《》|]", "", h))
        for n, h in written
    )
    index = """<!DOCTYPE html><html lang="{lang}"><head><meta charset="utf-8">
<title>App Store screenshots — {lang}</title>
<style>body{{font-family:-apple-system,sans-serif;padding:40px;line-height:2}}a{{color:#3A4A63}}</style>
</head><body><h1>App Store スクリーンショット — {lang} ({count} 枚)</h1><ol>{links}</ol>
<p><a href="../index.html">&larr; ロケール一覧に戻る</a></p></body></html>""".format(
        lang=locale, count=len(written), links=links)
    with open(os.path.join(out_dir, "index.html"), "w", encoding="utf-8") as f:
        f.write(index)
    print("wrote", os.path.join(out_dir, "index.html"))
    return written


def main():
    results = {}
    for locale in LOCALES:
        results[locale] = build_locale(locale)

    # トップレベル index (ロケール一覧)
    items = "\n".join(
        '<li><a href="{loc}/index.html">{loc}</a> — {n} 枚生成</li>'.format(loc=loc, n=len(results[loc]))
        for loc in LOCALES
    )
    top_index = """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">
<title>App Store screenshots v3 (multi-locale)</title>
<style>body{{font-family:-apple-system,sans-serif;padding:40px;line-height:2}}a{{color:#3A4A63}}</style>
</head><body><h1>App Store スクリーンショット v3 (多言語)</h1><ul>{items}</ul></body></html>""".format(items=items)
    with open(os.path.join(HERE, "index.html"), "w", encoding="utf-8") as f:
        f.write(top_index)
    print("wrote", os.path.join(HERE, "index.html"))


if __name__ == "__main__":
    main()
