import Foundation

enum Demo {
    static var mode: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-shot"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static var on: Bool { mode != nil }
    static var openFirst: Bool { mode == "player" }
    static func items(_ dir: URL) -> [Recording] {
        let names = ["جلسهٔ تیم — برنامهٔ دی", "کلاسِ زبان، درسِ ۷", "ایدهٔ آهنگ", "مصاحبه با مشتری", "یادداشتِ صوتی خرید"]
        let durs: [Double] = [2_412, 3_506, 94, 1_268, 41]
        return names.enumerated().map { i, n in
            Recording(url: dir.appendingPathComponent(n + ".m4a"), name: n, date: Date().addingTimeInterval(-Double(i) * 86400 * 0.9 - 1800),
                      duration: durs[i], size: Int64(durs[i] * 6_000))
        }
    }
}
