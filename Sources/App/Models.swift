import Foundation
import SwiftUI

/// یک منبع (PDF، لینک یا متن). متنش روی سرور است (۳۰ روز پس از آخرین استفاده)؛ این‌جا فقط مشخصات.
struct Source: Codable, Hashable, Identifiable {
    var id: String              // شناسهٔ سرور
    var title: String
    var kind: String            // pdf | scan | url | text
    var pages: Int
    var chars: Int
    var preview: String
    var added = Date()

    var icon: String {
        switch kind { case "url": return "link"; case "text": return "text.alignright"; case "scan": return "doc.viewfinder"; default: return "doc.fill" }
    }
    var sizeText: String {
        let p = pages > 1 ? Fmt.num(pages) + " صفحه · " : ""
        return p + Fmt.num(max(1, chars / 1000)) + " هزار نویسه"
    }
}

struct Cite: Codable, Hashable { var source: Int; var page: Int; var quote: String }
struct Point: Codable, Hashable { var text: String; var source: Int; var page: Int }
struct Term: Codable, Hashable { var term: String; var meaning: String }
struct FlashCard: Codable, Hashable { var q: String; var a: String; var page: Int }
struct Question: Codable, Hashable { var q: String; var options: [String]; var answer: Int; var why: String; var page: Int }
struct OutlineNode: Codable, Hashable, Identifiable {
    var id = UUID()
    var text: String
    var children: [OutlineNode]
}

struct Summary: Codable, Hashable {
    var title = ""
    var summary = ""
    var points: [Point] = []
    var terms: [Term] = []
    var questions: [String] = []
    var length = "medium"
    var created = Date()
}

struct QA: Codable, Hashable, Identifiable {
    var id = UUID()
    var q: String
    var a: String
    var cites: [Cite] = []
    var followups: [String] = []
}

struct Notebook: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    var sources: [Source] = []
    var summary: Summary?
    var chat: [QA] = []
    var cards: [FlashCard] = []
    var quiz: [Question] = []
    var outline: [OutlineNode] = []
    var created = Date()
    var updated = Date()
    var emoji = "📘"

    var sourceIds: [String] { sources.map(\.id) }
    var totalChars: Int { sources.reduce(0) { $0 + $1.chars } }
}

enum Parse {
    static func int(_ v: Any?) -> Int { (v as? NSNumber)?.intValue ?? Int(v as? String ?? "") ?? 0 }
    static func source(_ r: [String: Any]) -> Source {
        Source(id: r["id"] as? String ?? "", title: r["title"] as? String ?? "", kind: r["kind"] as? String ?? "pdf",
               pages: int(r["pages"]), chars: int(r["chars"]), preview: r["preview"] as? String ?? "")
    }
    static func summary(_ r: [String: Any], length: String) -> Summary {
        Summary(title: r["title"] as? String ?? "", summary: r["summary"] as? String ?? "",
                points: (r["points"] as? [[String: Any]] ?? []).map { Point(text: $0["text"] as? String ?? "", source: int($0["source"]), page: int($0["page"])) },
                terms: (r["terms"] as? [[String: Any]] ?? []).map { Term(term: $0["term"] as? String ?? "", meaning: $0["meaning"] as? String ?? "") },
                questions: r["questions"] as? [String] ?? [], length: length)
    }
    static func qa(_ q: String, _ r: [String: Any]) -> QA {
        QA(q: q, a: r["answer"] as? String ?? "",
           cites: (r["cites"] as? [[String: Any]] ?? []).map { Cite(source: int($0["source"]), page: int($0["page"]), quote: $0["quote"] as? String ?? "") },
           followups: r["followups"] as? [String] ?? [])
    }
    static func cards(_ r: [String: Any]) -> [FlashCard] {
        (r["cards"] as? [[String: Any]] ?? []).map { FlashCard(q: $0["q"] as? String ?? "", a: $0["a"] as? String ?? "", page: int($0["page"])) }
            .filter { !$0.q.isEmpty }
    }
    static func quiz(_ r: [String: Any]) -> [Question] {
        (r["questions"] as? [[String: Any]] ?? []).map {
            Question(q: $0["q"] as? String ?? "", options: $0["options"] as? [String] ?? [], answer: int($0["answer"]),
                     why: $0["why"] as? String ?? "", page: int($0["page"]))
        }.filter { $0.options.count >= 2 }
    }
    static func outline(_ r: [String: Any]) -> [OutlineNode] {
        func node(_ o: [String: Any]) -> OutlineNode {
            OutlineNode(text: o["text"] as? String ?? "", children: (o["children"] as? [[String: Any]] ?? []).map(node))
        }
        return (r["nodes"] as? [[String: Any]] ?? []).map(node)
    }
    static func cost(_ r: [String: Any]) -> Int { int(r["cost_rial"]) }
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    private let d = UserDefaults.standard

    @Published var books: [Notebook] = [] { didSet { save() } }

    private init() {
        if Demo.on { Demo.fillStore(self); return }
        if let data = d.data(forKey: "books"), let v = try? JSONDecoder().decode([Notebook].self, from: data) { books = v }
    }

    private func save() {
        guard !Demo.on else { return }
        if let data = try? JSONEncoder().encode(books) { d.set(data, forKey: "books") }
    }

    func book(_ id: UUID) -> Notebook? { books.first { $0.id == id } }

    @discardableResult
    func create(_ title: String) -> Notebook {
        let emojis = ["📘", "📗", "📙", "📕", "📓", "🧠", "🔬", "📐", "⚖️", "💼", "🩺", "🏛️"]
        var b = Notebook(title: title)
        b.emoji = emojis[books.count % emojis.count]
        books.insert(b, at: 0)
        return b
    }

    func edit(_ id: UUID, _ f: (inout Notebook) -> Void) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        f(&books[i])
        books[i].updated = Date()
    }

    func remove(_ id: UUID) {
        if let b = book(id) { for s in b.sources { Task { await Api.shared.deleteSource(s.id) } } }
        books.removeAll { $0.id == id }
    }
}

enum Fmt {
    private static let digits: [Character] = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]

    static func fa(_ s: String) -> String {
        String(s.map { c in
            if let v = c.wholeNumberValue, c.isASCII { return digits[v] }
            return c
        })
    }

    static func num(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US")
        f.usesGroupingSeparator = true
        f.groupingSize = 3
        f.groupingSeparator = "٬"
        return fa(f.string(from: NSNumber(value: n)) ?? "\(n)")
    }

    static func toman(rial: Int) -> String { num(rial / 10) + " تومان" }

    static func jalali(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .persian)
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "d MMMM، HH:mm"
        return f.string(from: date)
    }

    /// ارجاعِ منبع/صفحه: «منبعِ ۱، ص ۳»
    static func cite(_ source: Int, _ page: Int, many: Bool) -> String {
        let s = many ? "منبعِ " + num(max(1, source)) : ""
        let p = page > 0 ? "ص " + num(page) : ""
        return [s, p].filter { !$0.isEmpty }.joined(separator: "، ")
    }
}
