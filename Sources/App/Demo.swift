import SwiftUI
import UIKit

/// حالتِ نمایشی برای اسکرین‌شات‌ها (`-shot home|editor`): استیکرهای نمونه بدونِ عکسِ واقعی.
enum Demo {
    static var mode: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-shot"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static var on: Bool { mode != nil }
    static var editor: EditorItem? { mode == "editor" ? EditorItem(image: sample(0)) : nil }

    /// یک «عکس» ساده: ایموجیِ بزرگ روی پس‌زمینهٔ رنگی.
    static func sample(_ i: Int) -> UIImage {
        let e = ["🐱", "🐶", "🌻", "🍕", "😎", "🦊", "🎉", "☕️", "🚀"][i % 9]
        let bg = [UIColor.systemTeal, .systemOrange, .systemIndigo, .systemPink, .systemGreen, .systemYellow][i % 6]
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 800, height: 800), format: f).image { _ in
            bg.withAlphaComponent(0.35).setFill(); UIRectFill(CGRect(x: 0, y: 0, width: 800, height: 800))
            (e as NSString).draw(in: CGRect(x: 150, y: 120, width: 520, height: 560), withAttributes: [.font: UIFont.systemFont(ofSize: 440)])
        }
    }

    static func library(_ dir: URL) -> [URL] {
        let texts = ["سلام!", "مرسی 🙏", "", "عالیه", "", "کجایی؟", "", "خسته نباشی", ""]
        return (0..<9).compactMap { i in
            let u = dir.appendingPathComponent("demo-\(i).png")
            let e = ["🐱", "🐶", "🌻", "🍕", "😎", "🦊", "🎉", "☕️", "🚀"][i]
            let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
            let img = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400), format: f).image { _ in
                (e as NSString).draw(in: CGRect(x: 40, y: 20, width: 330, height: 330), withAttributes: [.font: UIFont.systemFont(ofSize: 280)])
            }
            let st = StickerMaker.render(StickerMaker.outline(img, radius: 10), text: texts[i], color: .black, top: false)
            try? st.pngData()?.write(to: u)
            return u
        }
    }
}
