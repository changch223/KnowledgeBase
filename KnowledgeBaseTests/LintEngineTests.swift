//
//  LintEngineTests.swift
//  KnowledgeTreeTests
//
//  spec 058 — LintEngine 6 step の idempotent + 各 step 単体テスト。
//  Mock LM + in-memory ModelContainer + AutoCategoryClassifier stub。
//

import Testing
import Foundation
import SwiftData
@testable import KnowledgeBase

// i18n Phase B (言語混在バグ修正): 一部テストが withPipelineLanguage 経由で
// PipelineLanguage.current の実プロセス状態 (UserDefaults + static cache) を書き換える。
// 他 suite との並列実行で読み書きが競合しないよう直列化する (CategoryRegistryTests 等と同パターン)。
@Suite(.serialized)
@MainActor
struct LintEngineTests {

    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: SharedSchema.all, configurations: configuration)
    }

    // MARK: - 1. Levenshtein 編集距離 (純関数)

    @Test func testLevenshteinDistance() {
        #expect(DefaultLintEngine.levenshtein("", "") == 0)
        #expect(DefaultLintEngine.levenshtein("a", "") == 1)
        #expect(DefaultLintEngine.levenshtein("", "a") == 1)
        #expect(DefaultLintEngine.levenshtein("OpenAI", "OpenAI") == 0)
        #expect(DefaultLintEngine.levenshtein("OpenAI", "openai") == 3)  // O→o, A→a, I→i
        #expect(DefaultLintEngine.levenshtein("openai", "open ai") == 1)  // space 1 insertion
        #expect(DefaultLintEngine.levenshtein("apple", "ample") == 1)  // p→m substitution
    }

    // MARK: - 2. Step 1: ConceptPage merge (重複統合)

    @Test func testMergeDuplicateConceptPages() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let page1 = ConceptPage(name: "OpenAI", categoryRaw: "テクノロジー", isStale: false)
        page1.updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let page2 = ConceptPage(name: "Open AI", categoryRaw: "テクノロジー", isStale: false)  // 編集距離 1
        page2.updatedAt = Date(timeIntervalSince1970: 1_700_000_100)  // 新しい
        context.insert(page1)
        context.insert(page2)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        // 1 件 merge
        #expect(result.mergedCount == 1)

        // page2 が winner として残る (updatedAt 新)
        let remaining = (try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []
        #expect(remaining.count == 1)
        #expect(remaining[0].name == "Open AI")
        // page1.name が nameAliases に入る
        #expect(remaining[0].nameAliases.contains("OpenAI"))

        // LintLog 記録
        let logs = (try? context.fetch(FetchDescriptor<LintLog>())) ?? []
        #expect(logs.contains { $0.action == .merge })
    }

    // MARK: - 3. Step 1 idempotent (2 回実行で同結果)

    @Test func testMergeIsIdempotent() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let page1 = ConceptPage(name: "OpenAI", categoryRaw: "テクノロジー", isStale: false)
        let page2 = ConceptPage(name: "Open AI", categoryRaw: "テクノロジー", isStale: false)
        page2.updatedAt = page1.updatedAt.addingTimeInterval(10)
        context.insert(page1)
        context.insert(page2)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        _ = await engine.runFullLintLoop()
        let result2 = await engine.runFullLintLoop()

        // 2 回目は merge 候補ゼロ (idempotent)
        #expect(result2.mergedCount == 0)
    }

    // MARK: - 4. Step 1: 異なる category は merge しない

    @Test func testMergeRespectsCategoryBoundary() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let page1 = ConceptPage(name: "Apple", categoryRaw: "テクノロジー", isStale: false)
        let page2 = ConceptPage(name: "Apple", categoryRaw: "食品", isStale: false)  // 同名、異 category
        context.insert(page1)
        context.insert(page2)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        #expect(result.mergedCount == 0)  // category 違いで merge しない
        let remaining = (try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []
        #expect(remaining.count == 2)
    }

    // MARK: - 5. Step 2: ConceptPage 孤立 cleanup

    @Test func testDeleteOrphanedConceptPage() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 関連記事 0 件 + 60 日前 + isFollowing=false な ConceptPage
        let orphan = ConceptPage(name: "Old", categoryRaw: "テクノロジー", isFollowing: false, isStale: false)
        orphan.updatedAt = Date.now.addingTimeInterval(-61 * 86400)
        context.insert(orphan)

        // 関連記事 1 件 (1 件ちょうど = 削除候補)
        let article = Article(url: "https://example.com", title: "Test")
        context.insert(article)
        let almostOrphan = ConceptPage(name: "AlmostOrphan", categoryRaw: "テクノロジー", isFollowing: false, isStale: false)
        almostOrphan.relatedArticles = [article]
        almostOrphan.updatedAt = Date.now.addingTimeInterval(-61 * 86400)
        context.insert(almostOrphan)

        // spec 109: 山水クイズで濃くした山も保護
        let played = ConceptPage(name: "Mountain Log", categoryRaw: "テクノロジー", userUnderstanding: 1, isFollowing: false, isStale: false)
        played.updatedAt = Date.now.addingTimeInterval(-61 * 86400)
        context.insert(played)

        // isFollowing=true なら保護
        let protected = ConceptPage(name: "Protected", categoryRaw: "テクノロジー", isFollowing: true, isStale: false)
        protected.updatedAt = Date.now.addingTimeInterval(-61 * 86400)
        context.insert(protected)

        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        // 2 件削除 (orphan + almostOrphan)、protected は残る
        #expect(result.deletedConceptPageCount == 2)
        let remaining = (try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []
        #expect(remaining.contains { $0.name == "Protected" })
        #expect(!remaining.contains { $0.name == "Old" })
        #expect(remaining.contains { $0.name == "Mountain Log" })
    }

    // MARK: - 6. Step 3: Tag 孤立 cleanup

    @Test func testDeleteOrphanedTags() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let tag1 = KnowledgeBase.Tag(name: "OrphanTag")
        let tag2 = KnowledgeBase.Tag(name: "ActiveTag")
        let article = Article(url: "https://example.com", title: "Test")
        article.tags = [tag2]
        context.insert(tag1)
        context.insert(tag2)
        context.insert(article)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        #expect(result.deletedTagCount == 1)
        let remaining = (try? context.fetch(FetchDescriptor<KnowledgeBase.Tag>())) ?? []
        #expect(remaining.count == 1)
        #expect(remaining[0].name == "ActiveTag")
    }

    // MARK: - 7. Step 4: link 強化

    @Test func testLinkOrphanedConceptPages() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 3 件の同 category ConceptPage、すべて links 0
        // 名前は merge されないよう編集距離 > 2 にする (Alpha / Beta / Gamma)
        let page1 = ConceptPage(name: "Alpha", categoryRaw: "テクノロジー")
        let page2 = ConceptPage(name: "BetaCorp", categoryRaw: "テクノロジー")
        let page3 = ConceptPage(name: "Gamma", categoryRaw: "テクノロジー")
        context.insert(page1)
        context.insert(page2)
        context.insert(page3)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        // 3 件全てに link 追加された
        #expect(result.linkedCount == 3)
    }

    // MARK: - 8. LintLog 永続化 + cap

    @Test func testLintLogIsPersisted() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let page1 = ConceptPage(name: "OpenAI", categoryRaw: "テクノロジー", isStale: false)
        let page2 = ConceptPage(name: "Open AI", categoryRaw: "テクノロジー", isStale: false)
        page2.updatedAt = page1.updatedAt.addingTimeInterval(10)
        context.insert(page1)
        context.insert(page2)
        try context.save()

        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        _ = await engine.runFullLintLoop()

        let logs = (try? context.fetch(FetchDescriptor<LintLog>())) ?? []
        #expect(!logs.isEmpty)
        #expect(logs.contains { $0.action == .merge })
        #expect(logs.first?.targetName == "OpenAI")
    }

    // MARK: - 9. LintLoopResult 集計

    @Test func testFullLoopResultSummary() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 何もデータなし
        let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        #expect(result.totalOperations == 0)
        #expect(result.elapsedSeconds >= 0)
    }

    // MARK: - 10. inactiveCleanupDays 注入で deterministic

    @Test func testInactiveCleanupDaysIsInjectable() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        let page = ConceptPage(name: "Recent", categoryRaw: "テクノロジー", isFollowing: false, isStale: false)
        page.updatedAt = Date.now.addingTimeInterval(-5 * 86400)  // 5 日前
        context.insert(page)
        try context.save()

        // 閾値 3 日 → 削除候補
        let engine = DefaultLintEngine(context: context, inactiveCleanupDays: 3, loopMarker: InMemoryLintLoopMarker())
        let result = await engine.runFullLintLoop()

        #expect(result.deletedConceptPageCount == 1)
    }

    // MARK: - spec 076: resumable バッチ整理

    @Test func testReclassifyBatchIsResumable() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 5 タグ (categoryRaw nil)、各タグに記事 1 件付けて orphan 削除を回避。
        for i in 0..<5 {
            let tag = KnowledgeBase.Tag(name: "tag\(i)")
            context.insert(tag)
            let article = Article(url: "https://example.com/\(i)", title: "記事\(i)", savedAt: .now)
            context.insert(article)
            tag.articles = [article]
        }
        try context.save()

        let classifier = InMemoryAutoCategoryClassifier(mapping: [:], defaultCategory: "テクノロジー")
        let marker = InMemoryLintLoopMarker()
        let engine = DefaultLintEngine(
            context: context,
            categoryClassifier: classifier,
            loopMarker: marker
        )

        // batch1: 2 件処理、残り 3、未完走、周回マーカー設定
        let b1 = await engine.runBatch(maxTags: 2)
        #expect(b1.reclassifiedCount == 2)
        #expect(b1.remainingTags == 3)
        #expect(b1.loopComplete == false)
        #expect(marker.loopStartedAt != nil)

        // batch2: さらに 2 件、残り 1
        let b2 = await engine.runBatch(maxTags: 2)
        #expect(b2.remainingTags == 1)
        #expect(b2.loopComplete == false)

        // batch3: 残り 1 件処理 → 1 周完走、マーカー clear
        let b3 = await engine.runBatch(maxTags: 2)
        #expect(b3.remainingTags == 0)
        #expect(b3.loopComplete == true)
        #expect(marker.loopStartedAt == nil)

        // 全タグが処理済 (lastLintedAt set) + テクノロジー に分類済
        let tags = try context.fetch(FetchDescriptor<KnowledgeBase.Tag>())
        #expect(tags.count == 5)
        #expect(tags.allSatisfy { $0.lastLintedAt != nil })
        #expect(tags.allSatisfy { $0.categoryRaw == "テクノロジー" })
    }

    @Test func testRunBatchResumesFromInterruptedLoop() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        for i in 0..<4 {
            let tag = KnowledgeBase.Tag(name: "t\(i)")
            context.insert(tag)
            let article = Article(url: "https://example.com/r\(i)", title: "r\(i)", savedAt: .now)
            context.insert(article)
            tag.articles = [article]
        }
        try context.save()

        let classifier = InMemoryAutoCategoryClassifier(mapping: [:], defaultCategory: "テクノロジー")
        let marker = InMemoryLintLoopMarker()
        let engine = DefaultLintEngine(context: context, categoryClassifier: classifier, loopMarker: marker)

        // 2 件だけ処理して「中断」(loopComplete=false、マーカーは残る)
        let b1 = await engine.runBatch(maxTags: 2)
        #expect(b1.loopComplete == false)
        let started = marker.loopStartedAt
        #expect(started != nil)

        // 次の batch は新周回でなく「続き」: マーカーは据え置きで残り 2 件を処理して完走
        let b2 = await engine.runBatch(maxTags: 10)
        #expect(marker.loopStartedAt == started || marker.loopStartedAt == nil)  // 完走で nil
        #expect(b2.loopComplete == true)
        #expect(b2.reclassifiedCount == 2)  // 続きの 2 件だけ (最初の 2 件は再処理しない)
    }

    // MARK: - spec 077: 再ヒール (タイミング競合の解消)

    @Test func testHealConceptsForTagFixesOtherConcept() throws {
        let container = try makeContainer()
        let context = container.mainContext

        let article = Article(url: "https://example.com/ai", title: "AI 記事", savedAt: .now)
        context.insert(article)
        let tag = KnowledgeBase.Tag(name: "人工知能", categoryRaw: "テクノロジー")  // 分類完了済を模す
        context.insert(tag)
        article.tags = [tag]
        let page = ConceptPage(name: "人工知能", categoryRaw: "その他", summary: "x", updatedAt: .now)
        context.insert(page)
        page.relatedArticles = [article]  // inverse で article.relatedConcepts に page が入る
        try context.save()

        // タグ分類完了時に呼ばれる再ヒール → [その他] 概念が実カテゴリへ
        ConceptSynthesisCommon.healConcepts(forTag: tag, context: context, refreshTrigger: nil)

        #expect(page.categoryRaw == "テクノロジー")
    }

    // MARK: - spec 077: 新カテゴリ昇格 (その他 クラスタ → AI 命名 → 動的追加)

    @Test func testInsertCategoryIsIdempotent() throws {
        let container = try makeContainer()
        let registry = CategoryRegistry(context: container.mainContext)
        #expect(registry.insertCategory(name: "不動産", definition: "d") == true)
        #expect(registry.insertCategory(name: "不動産", definition: "d2") == false)  // 重複は skip
        #expect(registry.insertCategory(name: "ふどうさん", definition: "d") == true)  // 別名は別物
    }

    @Test func testPromoteCategoryFromOtherCluster() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 凝集した その他 概念 6 件。
        // ※名前は編集距離の大きい別物 (step1 merge は編集距離≤2+同カテゴリで統合するため)。
        // ※embedding は pairwise cosine ≈0.6: 昇格クラスタ閾値(0.55)は超えるが、spec 078 の
        //   意味統合閾値(0.88)未満 → 昇格前に merge されない (各概念に直交した個別成分を与える)。
        let clusterNames = ["賃貸契約", "住宅ローン", "建ぺい率", "登記簿謄本", "定期借地権", "物件価格査定"]
        for (i, name) in clusterNames.enumerated() {
            var vec = [Float](repeating: 0, count: 8)
            vec[0] = 0.7746        // 共有成分
            vec[i + 1] = 0.6325    // 各概念に直交した個別成分 → pairwise cosine = 0.7746² ≈ 0.6
            let p = ConceptPage(name: name, categoryRaw: "その他", summary: "s", updatedAt: .now)
            p.embedding = vec.asEmbeddingData
            context.insert(p)
        }
        // 無関係な その他 概念 (別方向 = クラスタに入らない)
        let outlier = ConceptPage(name: "孤立", categoryRaw: "その他", summary: "s", updatedAt: .now)
        var outlierVec = [Float](repeating: 0, count: 8)
        outlierVec[7] = 1
        outlier.embedding = outlierVec.asEmbeddingData
        context.insert(outlier)
        try context.save()

        let mock = MockLanguageModelSession()
        mock.nextTopicNameResult = .success(TopicNameOutput(name: "不動産"))
        let registry = CategoryRegistry(context: context)
        let engine = DefaultLintEngine(
            context: context,
            loopMarker: InMemoryLintLoopMarker(),
            session: mock,
            categoryRegistry: registry
        )

        _ = await engine.runBatch(maxTags: 15)

        // 新カテゴリ「不動産」が動的追加された
        let cats = (try? context.fetch(FetchDescriptor<CategoryDefinition>())) ?? []
        #expect(cats.contains { $0.name == "不動産" && !$0.isSeed })
        // クラスタ 6 概念が「不動産」に再割当
        let pages = (try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []
        let promoted = pages.filter { $0.categoryRaw == "不動産" }
        #expect(promoted.count == 6)
        // 孤立は その他 のまま
        #expect(pages.first { $0.name == "孤立" }?.categoryRaw == "その他")
        // LintLog 記録
        let logs = (try? context.fetch(FetchDescriptor<LintLog>())) ?? []
        #expect(logs.contains { $0.action == .promoteCategory })
    }

    @Test func testPromoteSkippedBelowMinClusterSize() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        // 3 件のみ (minClusterSize=5 未満) → 昇格しない
        let vec: [Float] = [1, 0, 0, 0]
        for i in 0..<3 {
            let p = ConceptPage(name: "概念\(i)", categoryRaw: "その他", summary: "s", updatedAt: .now)
            p.embedding = vec.asEmbeddingData
            context.insert(p)
        }
        try context.save()

        let mock = MockLanguageModelSession()
        mock.nextTopicNameResult = .success(TopicNameOutput(name: "不動産"))
        let registry = CategoryRegistry(context: context)
        let engine = DefaultLintEngine(
            context: context,
            loopMarker: InMemoryLintLoopMarker(),
            session: mock,
            categoryRegistry: registry
        )
        _ = await engine.runBatch(maxTags: 15)

        let cats = (try? context.fetch(FetchDescriptor<CategoryDefinition>())) ?? []
        #expect(!cats.contains { $0.name == "不動産" })  // 昇格なし
    }

    // MARK: - spec 078: embedding 意味統合 (Apple/Apple Inc, 生成AI/LLM)

    @Test func testMergeBySemanticEmbedding() async throws {
        let container = try makeContainer()
        let context = container.mainContext

        // 語彙的に遠い (Levenshtein>2) が embedding 同一 (cosine 1.0) + 同 kind + 同カテゴリ → 統合
        let vec: [Float] = [1, 0, 0, 0]
        let p1 = ConceptPage(name: "Apple", categoryRaw: "テクノロジー", isStale: false)
        p1.embedding = vec.asEmbeddingData
        p1.updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let p2 = ConceptPage(name: "Apple Inc", categoryRaw: "テクノロジー", isStale: false)  // canonical "apple inc"、距離4
        p2.embedding = vec.asEmbeddingData
        p2.updatedAt = Date(timeIntervalSince1970: 1_700_000_100)  // 新しい = winner
        context.insert(p1)
        context.insert(p2)
        try context.save()

        let result = await DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker()).runFullLintLoop()
        #expect(result.mergedCount == 1)
        let remaining = (try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []
        #expect(remaining.count == 1)
        #expect(remaining[0].name == "Apple Inc")
        #expect(remaining[0].nameAliases.contains("Apple"))  // loser 名は alias で保持 (可逆)
    }

    @Test func testNoMergeWhenKindDiffers() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let vec: [Float] = [1, 0, 0, 0]
        let p1 = ConceptPage(name: "Apple", categoryRaw: "テクノロジー", isStale: false)
        p1.embedding = vec.asEmbeddingData
        p1.kind = .person
        let p2 = ConceptPage(name: "Apple Inc", categoryRaw: "テクノロジー", isStale: false)
        p2.embedding = vec.asEmbeddingData
        p2.kind = .concept
        context.insert(p1)
        context.insert(p2)
        try context.save()

        let result = await DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker()).runFullLintLoop()
        #expect(result.mergedCount == 0)  // kind 不一致 → 統合しない
        #expect(((try? context.fetch(FetchDescriptor<ConceptPage>())) ?? []).count == 2)
    }

    @Test func testNoMergeWhenEmbeddingDissimilar() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let p1 = ConceptPage(name: "Apple", categoryRaw: "テクノロジー", isStale: false)
        p1.embedding = ([1, 0, 0, 0] as [Float]).asEmbeddingData
        let p2 = ConceptPage(name: "Orange Corp", categoryRaw: "テクノロジー", isStale: false)  // 名前も遠い
        p2.embedding = ([0, 1, 0, 0] as [Float]).asEmbeddingData  // cosine 0
        context.insert(p1)
        context.insert(p2)
        try context.save()

        let result = await DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker()).runFullLintLoop()
        #expect(result.mergedCount == 0)  // 低 cosine → 統合しない
    }

    // MARK: - i18n Phase B (言語混在バグ修正): CategorySeed 言語 heal

    @Test func testCategoryLanguageHealMappingIsIndexAligned() {
        let mapping = DefaultLintEngine.categoryLanguageHealMapping(currentLanguage: .zhHans)
        #expect(mapping["テクノロジー"] == "科技")
        #expect(mapping["その他"] == "其他")
        // 共有名 (健康) は foreign でないので mapping 対象外
        #expect(mapping["健康"] == nil)
    }

    @Test func testHealCategoryLanguageRewritesForeignCategoryRawUnderZhHans() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        // Minor 2 の早期 return ガードは「foreign シード名を持つ CategoryDefinition が
        // registry に無ければ heal 対象なし」と判定する。実運用では起動時に必ず seed 済のため、
        // ここでも ja (Tag.categoryRaw の元言語) のシードを、言語切替前 (ja のまま) に先行 seed して
        // 現実の状態を再現する。
        CategoryRegistry(context: context).seedIfNeeded()

        try await withPipelineLanguage(.zhHans) {
            // ja のシード名 (テクノロジー) が付いた Tag。zh-Hans パイプラインでは foreign。
            let article1 = Article(url: "https://example.com/1", title: "記事1")
            context.insert(article1)
            let tag = KnowledgeBase.Tag(name: "AI", categoryRaw: "テクノロジー")
            context.insert(tag)
            tag.articles = [article1]

            // 共有名 (健康) が付いた Tag。foreign でないので no-op のはず。
            let article2 = Article(url: "https://example.com/2", title: "記事2")
            context.insert(article2)
            let healthTag = KnowledgeBase.Tag(name: "睡眠", categoryRaw: "健康")
            context.insert(healthTag)
            healthTag.articles = [article2]

            // ja のシード名 (経済) が付いた ConceptPage。foreign。
            let page = ConceptPage(name: "半導体", categoryRaw: "経済", summary: "s", updatedAt: .now)
            context.insert(page)
            page.relatedArticles = [article1]

            try context.save()

            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()

            #expect(tag.categoryRaw == "科技")
            #expect(page.categoryRaw == "经济")
            #expect(healthTag.categoryRaw == "健康")  // 共有名は no-op

            let logs = (try? context.fetch(FetchDescriptor<LintLog>())) ?? []
            #expect(logs.contains { $0.action == .healCategoryLanguage })
        }
    }

    @Test func testHealCategoryLanguageDoesNotHideForeignSeedCategoryDefinition() async throws {
        // Blocker fix: heal は CategoryDefinition を非表示化しない (旧仕様は un-hide 経路が無く、
        // ja→zh→ja のような言語往復のたびに前段の seed が隠れたまま積み上がり、最終的に共有名
        // (「健康」) 以外の候補が全滅する崩壊バグの原因だった)。
        // CategoryRegistry.activeCategories() の foreign フィルタが読み出し時に動的除外するので、
        // レジストリ側の物理的な非表示化は不要。
        let container = try makeContainer()
        let context = container.mainContext
        let registry = CategoryRegistry(context: context)
        registry.seedIfNeeded()  // ja (既定パイプライン) の 10 シードを seed

        try await withPipelineLanguage(.zhHans) {
            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()

            let defs = (try? context.fetch(FetchDescriptor<CategoryDefinition>())) ?? []
            let tech = defs.first { $0.name == "テクノロジー" }
            #expect(tech?.isHidden == false)  // foreign シードでも非表示化されない
            let health = defs.first { $0.name == "健康" }
            #expect(health?.isHidden == false)  // 共有名は no-op
        }
    }

    // MARK: - Blocker fix: 言語 round-trip で分類候補が崩壊しない (qa 再現手順のテスト化)

    @Test func testCategoryLanguageRoundTripDoesNotCollapseValidNames() async throws {
        // qa 再現条件: ja→zh-Hans→ja と切替えて各段で seedIfNeeded + runFullLintLoop (heal 含む) を
        // 実行しても、最終状態の validNames が ja シード 10 件のまま (旧バグでは共有名「健康」1 件に
        // 崩壊していた)。
        let container = try makeContainer()
        let context = container.mainContext
        let registry = CategoryRegistry(context: context)

        try await withPipelineLanguage(.ja) {
            registry.seedIfNeeded()
            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()
        }

        try await withPipelineLanguage(.zhHans) {
            registry.seedIfNeeded()
            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()
        }

        try await withPipelineLanguage(.ja) {
            registry.seedIfNeeded()
            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()

            let validNames = registry.validNames()
            #expect(validNames.count == 10)
            #expect(validNames == Set(CategorySeed.allSeeds(for: .ja).map(\.name)))
        }
    }

    @Test func testHealCategoryLanguageNoOpUnderJaPipelineWithoutForeignData() async throws {
        try await withPipelineLanguage(.ja) {
            let container = try makeContainer()
            let context = container.mainContext

            let article = Article(url: "https://example.com/ja", title: "記事")
            context.insert(article)
            let tag = KnowledgeBase.Tag(name: "AI", categoryRaw: "テクノロジー")
            context.insert(tag)
            tag.articles = [article]
            try context.save()

            let engine = DefaultLintEngine(context: context, loopMarker: InMemoryLintLoopMarker())
            _ = await engine.runFullLintLoop()

            #expect(tag.categoryRaw == "テクノロジー")  // 変化なし (zh シード名がそもそも存在しない)
            let logs = (try? context.fetch(FetchDescriptor<LintLog>())) ?? []
            #expect(!logs.contains { $0.action == .healCategoryLanguage })
        }
    }
}
