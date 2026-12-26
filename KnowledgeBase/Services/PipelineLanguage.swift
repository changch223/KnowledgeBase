//
//  PipelineLanguage.swift
//  KnowledgeTree
//
//  多言語対応 Phase A — 「AI が生成する知識の言語 (パイプライン言語)」を表す。
//  UI 表示言語 (端末の Localizable.xcstrings 解決) とは独立した概念で、
//  ユーザーごとに 1 つに固定される (docs/HANDOFF.md §2-2 の設計判断)。
//
//  - 保存値は App Group UserDefaults (`userDefaultsKey`) に
//    "ja" / "zh-Hans" / "zh-Hant" / "en" / "ko" / "es" / "de" /
//    "fr" / "it" / "pt-BR" で永続化。
//  - 未設定 (初回起動、既存ユーザー含む) は端末の優先言語から解決する (`fromPreferredLanguages`)。
//  - `current` はプロセス内キャッシュ付き (毎回 UserDefaults / Locale を読まない)。
//  - 実際の read/write は `LanguageSettingsStore` (protocol + UserDefaults/InMemory 実装) が担う。
//    本 enum は「値の意味」(表示名・prompt 指示文・embedding 言語・翻訳スキップ判定) を持つ。
//

import Foundation
import NaturalLanguage

enum PipelineLanguage: String, Sendable, CaseIterable {
    case ja
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en
    case ko
    case es
    case de
    case fr
    case it
    case ptBR = "pt-BR"

    /// App Group UserDefaults に保存する際のキー。`LanguageSettingsStore` も同じキーを使う (DRY)。
    static let userDefaultsKey = "settings.pipelineLanguage"

    /// プロセス内キャッシュ (毎回 UserDefaults / Locale を読まないため)。
    private static var cachedValue: PipelineLanguage?

    /// 現在の pipeline 言語。保存値優先、未設定なら端末の優先言語から解決する。
    /// テスト専用の上書き (task-local)。`withPipelineLanguage` が設定し、その task とその子 task にだけ効く。
    /// グローバル (UserDefaults / キャッシュ) を書き換えないので、並列実行される他のテストと干渉しない。
    /// 本番コードは設定しない (常に nil)。
    @TaskLocal static var testOverride: PipelineLanguage?

    static var current: PipelineLanguage {
        if let testOverride { return testOverride }
        if let cachedValue { return cachedValue }
        let defaults = UserDefaults(suiteName: AppGroup.identifier) ?? .standard
        let resolved = resolve(defaults: defaults, preferredLanguages: Locale.preferredLanguages)
        cachedValue = resolved
        return resolved
    }

    /// `current` の実体。UserDefaults / preferredLanguages を引数で受け取る純関数 (テスト容易化)。
    static func resolve(defaults: UserDefaults, preferredLanguages: [String]) -> PipelineLanguage {
        if let raw = defaults.string(forKey: userDefaultsKey), let stored = PipelineLanguage(rawValue: raw) {
            return stored
        }
        return fromPreferredLanguages(preferredLanguages)
    }

    /// 端末の優先言語リスト (`Locale.preferredLanguages` 形式) から解決する純関数。
    /// 上から順に見て、最初の対応言語を使う (iOS が画面の言語を選ぶ順番とほぼ同じ。
    /// 例外: pt-PT の次に英語がある端末では、画面は英語、AI は読みやすいポルトガル語になる)。
    /// 1 つも対応していなければ英語 (画面も英語になるので、AI の出力だけ日本語にならないように)。
    /// zh 系は繁体字判定 (Hant / TW / HK / MO) 以外を簡体字扱いにする。pt-PT も pt-BR を使う。
    static func fromPreferredLanguages(_ preferredLanguages: [String]) -> PipelineLanguage {
        if preferredLanguages.isEmpty { return .ja }
        return preferredLanguages.lazy.compactMap(supported).first ?? .en
    }

    private static func supported(_ identifier: String) -> PipelineLanguage? {
        let id = identifier.lowercased()
        switch id.split(whereSeparator: { "-_".contains($0) }).first {
        case "ja": return .ja
        case "zh":
            let hant = ["hant", "-tw", "-hk", "-mo"].contains { id.contains($0) } && !id.contains("hans")
            return hant ? .zhHant : .zhHans
        case "en": return .en
        case "ko": return .ko
        case "es": return .es
        case "de": return .de
        case "fr": return .fr
        case "it": return .it
        case "pt": return .ptBR
        default: return nil
        }
    }

    /// テスト / 設定変更後にプロセスキャッシュを無効化する。
    /// `LanguageSettingsStore.change(to:)` からも呼ばれる (変更を即座に `current` へ反映するため)。
    static func _resetForTesting() {
        cachedValue = nil
    }

    // MARK: - 表示・prompt 用の値

    /// その言語自身での呼び名 (自言語表記)。
    var endonym: String {
        switch self {
        case .ja: return "日本語"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .en: return "English"
        case .ko: return "한국어"
        case .es: return "Español"
        case .de: return "Deutsch"
        case .fr: return "Français"
        case .it: return "Italiano"
        case .ptBR: return "Português (Brasil)"
        }
    }

    /// 英語指示版 prompt (spec 106) で出力言語を指定するときの英語名。
    var englishName: String {
        switch self {
        case .ja: return "Japanese"
        case .zhHans: return "Simplified Chinese"
        case .zhHant: return "Traditional Chinese"
        case .en: return "English"
        case .ko: return "Korean"
        case .es: return "Spanish"
        case .de: return "German"
        case .fr: return "French"
        case .it: return "Italian"
        case .ptBR: return "Brazilian Portuguese"
        }
    }

    /// prompt 末尾に付ける「すべて◯◯で出力してください」相当の指示文。各言語で書く。
    var outputInstruction: String {
        switch self {
        case .ja: return "すべて日本語で出力してください。"
        case .zhHans: return "请全部使用简体中文输出。"
        case .zhHant: return "請全部使用繁體中文輸出。"
        case .en: return "Write all output in English."
        case .ko: return "모든 출력은 한국어로 작성하세요."
        case .es: return "Escribe toda la salida en español."
        case .de: return "Schreibe die gesamte Ausgabe auf Deutsch."
        case .fr: return "Rédige toute la sortie en français."
        case .it: return "Scrivi tutto l'output in italiano."
        case .ptBR: return "Escreva toda a saída em português do Brasil."
        }
    }

    /// i18n Phase B: 一般知識で答える際に使う hedge phrase の例 (言語別)。
    /// `ChatService.buildFallbackPrompt` / `buildAgentPrompt` の
    /// 「情報不足ならこれらの言い回しを使うこと」指示に埋め込む。
    /// (post-process の `HedgePhraseFilter` は日本語専用、こちらは prompt 指示側)。
    var hedgePhraseExamples: [String] {
        switch self {
        case .ja: return ["私の理解では", "一般的には", "あくまで概要として"]
        case .zhHans: return ["据我理解", "一般来说", "仅供参考"]
        case .zhHant: return ["據我理解", "一般來說", "僅供參考"]
        case .en: return ["As far as I understand", "Generally speaking", "For reference only"]
        case .ko: return ["제가 이해한 바로는", "일반적으로", "참고용으로만"]
        case .es: return ["Según tengo entendido", "Por lo general", "Solo a modo de referencia"]
        case .de: return ["Soweit ich es verstehe", "Im Allgemeinen", "Nur zur Orientierung"]
        case .fr: return ["D'après ce que je comprends", "En général", "À titre indicatif"]
        case .it: return ["Da quanto capisco", "In generale", "Solo a titolo indicativo"]
        case .ptBR: return ["Pelo que entendo", "De modo geral", "Apenas como referência"]
        }
    }

    /// i18n Phase B: 出力してはいけない禁止句の例 (言語別)。
    /// `ChatService.buildFallbackPrompt` / `buildAgentPrompt` の
    /// 「これらの言い回しは絶対に出力しないこと」指示に埋め込む。
    var bannedPhraseExamples: [String] {
        switch self {
        case .ja: return ["分かりません", "答えられません", "情報がありません", "知りません"]
        case .zhHans: return ["不知道", "无法回答", "没有相关信息", "不清楚"]
        case .zhHant: return ["不知道", "無法回答", "沒有相關資訊", "不清楚"]
        case .en: return ["I don't know", "I cannot answer", "No information available", "I'm not sure"]
        case .ko: return ["모릅니다", "답변할 수 없습니다", "관련 정보가 없습니다", "잘 모르겠습니다"]
        case .es: return ["No lo sé", "No puedo responder", "No hay información disponible", "No estoy seguro"]
        case .de: return ["Ich weiß es nicht", "Ich kann nicht antworten", "Keine Informationen verfügbar", "Ich bin mir nicht sicher"]
        case .fr: return ["Je ne sais pas", "Je ne peux pas répondre", "Aucune information disponible", "Je ne suis pas sûr"]
        case .it: return ["Non lo so", "Non posso rispondere", "Nessuna informazione disponibile", "Non sono sicuro"]
        case .ptBR: return ["Não sei", "Não posso responder", "Nenhuma informação disponível", "Não tenho certeza"]
        }
    }

    /// Translation framework (`TranslationSession`) に渡す BCP-47 ターゲット言語コード。
    var translationTargetBCP47: String {
        rawValue
    }

    /// `NLEmbedding.sentenceEmbedding(for:)` に渡す言語。
    /// zh-Hant も簡体字モデルを使う (Phase B で繁体字→簡体字正規化を足す想定)。
    var nlEmbeddingLanguage: NLLanguage {
        switch self {
        case .ja: return .japanese
        case .zhHans, .zhHant: return .simplifiedChinese
        case .en: return .english
        case .ko: return .korean
        case .es: return .spanish
        case .de: return .german
        case .fr: return .french
        case .it: return .italian
        case .ptBR: return .portuguese
        }
    }

    /// 検知された入力言語 (`LanguageDetector.detect` の戻り値) が、この pipeline 言語と
    /// 「翻訳不要」とみなせるほど一致するか。ja パイプラインは `.japanese` のみ一致、
    /// zh パイプライン (Hans/Hant どちらでも) は検知が zh-Hans/zh-Hant いずれでも一致する。
    /// en パイプラインは `.english` のみ一致する。ko/es/de/fr/it/pt は `LanguageDetector.detect` に専用
    /// case がないため `.other(raw)` で来る (`NLLanguage.korean/.spanish/.german` の rawValue は
    /// それぞれ "ko"/"es"/"de")、raw の prefix 判定で一致させる。
    func matches(detected: DetectedLanguage) -> Bool {
        switch (self, detected) {
        case (.ja, .japanese):
            return true
        case (.zhHans, .other(let raw)), (.zhHant, .other(let raw)):
            return raw.lowercased().hasPrefix("zh")
        case (.en, .english):
            return true
        case (.ko, .other(let raw)):
            return raw.lowercased().hasPrefix("ko")
        case (.es, .other(let raw)):
            return raw.lowercased().hasPrefix("es")
        case (.de, .other(let raw)):
            return raw.lowercased().hasPrefix("de")
        case (.fr, .other(let raw)):
            return raw.lowercased().hasPrefix("fr")
        case (.it, .other(let raw)):
            return raw.lowercased().hasPrefix("it")
        case (.ptBR, .other(let raw)):
            return raw.lowercased().hasPrefix("pt")  // 検知は "pt" で来る
        default:
            return false
        }
    }
}
