//
//  StarterPacks.swift
//  KnowledgeBase
//
//  spec 109 — 山水クイズの「見本」。自作の短い知識 (7 言語 × 3 パック × 3 件) を同梱 JSON から読む。
//  SwiftData には入れない (CloudKit 同期・AI backfill・整理ループ・検索に混ざるのを防ぐ)。
//

import Foundation

nonisolated struct StarterPack: Codable, Identifiable, Equatable, Sendable {
    struct Item: Codable, Equatable, Sendable {
        let title: String
        let insight: String
        let answer: String
        let wrong: [String]
        let note: String
    }
    let id: String
    let name: String
    let items: [Item]

    /// 山・進捗で使う ID (ユーザーのトピックの UUID と衝突しない)。
    var topicID: String { Self.topicIDPrefix + id }
    static let topicIDPrefix = "starter."

    var symbolName: String {
        switch id {
        case "sleep": return "moon"
        case "money": return "yensign.circle"
        default: return "sparkles"
        }
    }
}

nonisolated enum StarterPacks {
    static func packs(for language: String, bundle: Bundle = .main) -> [StarterPack] {
        let all = load(bundle: bundle)
        return all[language] ?? all["ja"] ?? []
    }

    private static func load(bundle: Bundle) -> [String: [StarterPack]] {
        guard let url = bundle.url(forResource: "StarterPacks", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [StarterPack]].self, from: data)) ?? [:]
    }
}
