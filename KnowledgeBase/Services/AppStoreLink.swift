//
//  AppStoreLink.swift
//  KnowledgeBase
//
//  spec 112 — App Store へのリンクと、共有する絵に入れる二次元コード。
//

import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

enum AppStoreLink {
    /// 国コードなし。開いた人の国のページに移る。
    static let page = URL(string: "https://apps.apple.com/app/id6785236967")!
    static let writeReview = URL(string: "https://apps.apple.com/app/id6785236967?action=write-review")!
    /// 連絡先はこのページにまとめる (届け先が変わってもアプリの更新がいらない)。
    static let contact = URL(string: "https://github.com/changch223/KnowledgeBase/blob/main/docs/support.md")!

    /// 1 マス = 1 点の二次元コード (まわりの余白込み)。表示側は補間なしで拡大する。
    @MainActor static let qrCode: UIImage? = {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(page.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }()
}
