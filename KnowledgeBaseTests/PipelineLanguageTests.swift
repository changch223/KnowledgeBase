//
//  PipelineLanguageTests.swift
//  KnowledgeTreeTests
//
//  多言語対応 Phase A — PipelineLanguage 純関数群のテスト。
//  `resolve(defaults:preferredLanguages:)` / `fromPreferredLanguages(_:)` は引数を全て
//  受け取る純関数なので、実 UserDefaults / 実 Locale に依存せず決定論的にテストできる。
//

import Testing
import Foundation
@testable import KnowledgeBase

struct PipelineLanguageTests {

    private func makeIsolatedDefaults() -> UserDefaults {
        let suiteName = "pipelineLanguage.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    // MARK: - resolve: 保存値優先

    @Test func testResolvePrefersStoredValueOverDeviceLanguage() {
        let defaults = makeIsolatedDefaults()
        defaults.set("zh-Hant", forKey: PipelineLanguage.userDefaultsKey)

        let resolved = PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["ja-JP"])

        #expect(resolved == .zhHant)
    }

    // MARK: - resolve: 未設定 → 端末言語 fallback

    @Test func testResolveFallsBackToDeviceLanguageWhenUnset() {
        let defaults = makeIsolatedDefaults()

        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["ja-JP"]) == .ja)
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["zh-Hans-CN"]) == .zhHans)
        // i18n Phase B: en は .en に解決する (Phase A では ja にフォールバックしていたが英語対応を追加)。
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["en-US"]) == .en)
        // i18n Phase C: ko/es/de も追加対応。
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["ko-KR"]) == .ko)
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["es-ES"]) == .es)
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["de-DE"]) == .de)
        // spec 113: 対応していない言語は、画面と同じ英語。
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: ["nl-NL"]) == .en)
        // 優先言語が空リストのときも安全に ja へ。
        #expect(PipelineLanguage.resolve(defaults: defaults, preferredLanguages: []) == .ja)
    }

    // MARK: - fromPreferredLanguages: zh-TW 等の繁体字判定

    @Test func testFromPreferredLanguagesMapsTraditionalChineseVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-TW"]) == .zhHant)
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-Hant-TW"]) == .zhHant)
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-HK"]) == .zhHant)
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-MO"]) == .zhHant)
    }

    @Test func testFromPreferredLanguagesMapsSimplifiedChineseVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-Hans-CN"]) == .zhHans)
        #expect(PipelineLanguage.fromPreferredLanguages(["zh-CN"]) == .zhHans)
        // 地域指定のない bare "zh" は簡体字扱い (繁体字マーカーなし)。
        #expect(PipelineLanguage.fromPreferredLanguages(["zh"]) == .zhHans)
    }

    // MARK: - fromPreferredLanguages: en 系

    @Test func testFromPreferredLanguagesMapsEnglishVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["en-US"]) == .en)
        #expect(PipelineLanguage.fromPreferredLanguages(["en-GB"]) == .en)
        #expect(PipelineLanguage.fromPreferredLanguages(["en"]) == .en)
    }

    // MARK: - fromPreferredLanguages: fr/it/pt と、対応していない言語 (spec 113)

    @Test func testFromPreferredLanguagesMapsFrenchItalianPortuguese() {
        for id in ["fr-FR", "fr-CA", "fr"] { #expect(PipelineLanguage.fromPreferredLanguages([id]) == .fr) }
        for id in ["it-IT", "it-CH", "it"] { #expect(PipelineLanguage.fromPreferredLanguages([id]) == .it) }
        for id in ["pt-BR", "pt-PT", "pt"] { #expect(PipelineLanguage.fromPreferredLanguages([id]) == .ptBR) }
    }

    /// iOS が画面の言語を選ぶのと同じく、最初に見つかった対応言語。なければ英語。
    @Test func testUnsupportedLanguageFollowsTheScreenLanguage() {
        #expect(PipelineLanguage.fromPreferredLanguages(["nl-NL", "fr-FR", "en-US"]) == .fr)
        #expect(PipelineLanguage.fromPreferredLanguages(["vi-VN", "ja-JP"]) == .ja)
        #expect(PipelineLanguage.fromPreferredLanguages(["ru-RU"]) == .en)
        // 前方一致で取り違えない (fil = フィリピン語、frr = 北フリジア語)
        #expect(PipelineLanguage.fromPreferredLanguages(["fil-PH"]) == .en)
        #expect(PipelineLanguage.fromPreferredLanguages(["frr"]) == .en)
    }

    @Test func testNewLanguagesMatchDetection() {
        #expect(PipelineLanguage.ptBR.matches(detected: .other("pt")))
        #expect(PipelineLanguage.fr.matches(detected: .other("fr")))
        #expect(PipelineLanguage.it.matches(detected: .other("it")))
        #expect(!PipelineLanguage.ptBR.matches(detected: .other("es")))
        #expect(PipelineLanguage(rawValue: "pt-BR") == .ptBR)
    }

    /// 言語名を足し忘れると、画面に英語や日本語が混ざる。
    @Test func testEveryLanguageShipsItsOwnScreensAndSamples() {
        for lang in PipelineLanguage.allCases {
            #expect(Bundle.main.localizations.contains(lang.rawValue), "\(lang.rawValue)")
            if lang != .ja { #expect(StarterPacks.packs(for: lang.rawValue) != StarterPacks.packs(for: "ja"), "\(lang.rawValue)") }
        }
    }

    // MARK: - fromPreferredLanguages: ko/es/de 系 (i18n Phase C)

    @Test func testFromPreferredLanguagesMapsKoreanVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["ko-KR"]) == .ko)
        #expect(PipelineLanguage.fromPreferredLanguages(["ko"]) == .ko)
    }

    @Test func testFromPreferredLanguagesMapsSpanishVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["es-MX"]) == .es)
        #expect(PipelineLanguage.fromPreferredLanguages(["es-ES"]) == .es)
        #expect(PipelineLanguage.fromPreferredLanguages(["es"]) == .es)
    }

    @Test func testFromPreferredLanguagesMapsGermanVariants() {
        #expect(PipelineLanguage.fromPreferredLanguages(["de-AT"]) == .de)
        #expect(PipelineLanguage.fromPreferredLanguages(["de-DE"]) == .de)
        #expect(PipelineLanguage.fromPreferredLanguages(["de"]) == .de)
    }

    // MARK: - endonym

    @Test func testEndonym() {
        #expect(PipelineLanguage.ja.endonym == "日本語")
        #expect(PipelineLanguage.zhHans.endonym == "简体中文")
        #expect(PipelineLanguage.zhHant.endonym == "繁體中文")
        #expect(PipelineLanguage.en.endonym == "English")
        #expect(PipelineLanguage.ko.endonym == "한국어")
        #expect(PipelineLanguage.es.endonym == "Español")
        #expect(PipelineLanguage.de.endonym == "Deutsch")
    }

    // MARK: - outputInstruction

    @Test func testOutputInstructionIsInTargetLanguage() {
        #expect(PipelineLanguage.ja.outputInstruction.contains("日本語"))
        #expect(PipelineLanguage.zhHans.outputInstruction.contains("简体中文"))
        #expect(PipelineLanguage.zhHant.outputInstruction.contains("繁體中文"))
        #expect(PipelineLanguage.en.outputInstruction.contains("English"))
        #expect(PipelineLanguage.ko.outputInstruction.contains("한국어"))
        #expect(PipelineLanguage.es.outputInstruction.contains("español"))
        #expect(PipelineLanguage.de.outputInstruction.contains("Deutsch"))
    }

    // MARK: - translationTargetBCP47

    @Test func testTranslationTargetBCP47MatchesRawValue() {
        #expect(PipelineLanguage.ja.translationTargetBCP47 == "ja")
        #expect(PipelineLanguage.zhHans.translationTargetBCP47 == "zh-Hans")
        #expect(PipelineLanguage.zhHant.translationTargetBCP47 == "zh-Hant")
        #expect(PipelineLanguage.en.translationTargetBCP47 == "en")
        #expect(PipelineLanguage.ko.translationTargetBCP47 == "ko")
        #expect(PipelineLanguage.es.translationTargetBCP47 == "es")
        #expect(PipelineLanguage.de.translationTargetBCP47 == "de")
    }

    // MARK: - matches(detected:)

    @Test func testMatchesJapanese() {
        #expect(PipelineLanguage.ja.matches(detected: .japanese))
        #expect(!PipelineLanguage.ja.matches(detected: .english))
        #expect(!PipelineLanguage.ja.matches(detected: .other("zh-Hans")))
        #expect(!PipelineLanguage.ja.matches(detected: .unknown))
    }

    @Test func testMatchesChineseAcceptsEitherHansOrHantDetection() {
        // zh パイプラインは Hans/Hant どちらの検知結果でも一致する (簡体/繁体は Phase A では区別しない)。
        #expect(PipelineLanguage.zhHans.matches(detected: .other("zh-Hans")))
        #expect(PipelineLanguage.zhHans.matches(detected: .other("zh-Hant")))
        #expect(PipelineLanguage.zhHant.matches(detected: .other("zh-Hans")))
        #expect(PipelineLanguage.zhHant.matches(detected: .other("zh-Hant")))

        #expect(!PipelineLanguage.zhHans.matches(detected: .japanese))
        #expect(!PipelineLanguage.zhHans.matches(detected: .english))
        #expect(!PipelineLanguage.zhHant.matches(detected: .other("en")))
    }

    @Test func testMatchesEnglish() {
        #expect(PipelineLanguage.en.matches(detected: .english))
        #expect(!PipelineLanguage.en.matches(detected: .japanese))
        #expect(!PipelineLanguage.en.matches(detected: .other("zh-Hans")))
        #expect(!PipelineLanguage.en.matches(detected: .unknown))
    }

    // i18n Phase C: ko/es/de は DetectedLanguage に専用 case がないため .other(raw) で来る。
    @Test func testMatchesKorean() {
        #expect(PipelineLanguage.ko.matches(detected: .other("ko")))
        #expect(!PipelineLanguage.ko.matches(detected: .japanese))
        #expect(!PipelineLanguage.ko.matches(detected: .english))
        #expect(!PipelineLanguage.ko.matches(detected: .other("es")))
        #expect(!PipelineLanguage.ko.matches(detected: .unknown))
    }

    @Test func testMatchesSpanish() {
        #expect(PipelineLanguage.es.matches(detected: .other("es")))
        #expect(!PipelineLanguage.es.matches(detected: .japanese))
        #expect(!PipelineLanguage.es.matches(detected: .english))
        #expect(!PipelineLanguage.es.matches(detected: .other("de")))
        #expect(!PipelineLanguage.es.matches(detected: .unknown))
    }

    @Test func testMatchesGerman() {
        #expect(PipelineLanguage.de.matches(detected: .other("de")))
        #expect(!PipelineLanguage.de.matches(detected: .japanese))
        #expect(!PipelineLanguage.de.matches(detected: .english))
        #expect(!PipelineLanguage.de.matches(detected: .other("ko")))
        #expect(!PipelineLanguage.de.matches(detected: .unknown))
    }
}
