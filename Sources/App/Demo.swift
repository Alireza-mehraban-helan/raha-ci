import SwiftUI

/// حالتِ نمایشی برای اسکرین‌شات‌ها: `-shot <mode>` و `-dark` (بدونِ شبکه).
enum Demo {
    static let mode: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-shot"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()
    static var on: Bool { mode != nil }
    static let dark: Bool = ProcessInfo.processInfo.arguments.contains("-dark")
    static let bookId = UUID()

    static var section: NbSection {
        switch mode {
        case "summary": return .summary
        case "ask": return .ask
        case "cards": return .cards
        case "quiz": return .quiz
        case "outline": return .outline
        default: return .sources
        }
    }

    @MainActor static var singleScreen: AnyView? {
        switch mode {
        case "sources", "summary", "ask", "cards", "quiz", "outline":
            return AnyView(NavigationStack { NotebookView(id: bookId) })
        case "wallet": return AnyView(NavigationStack { WalletView() })
        default: return nil
        }
    }

    @MainActor static func fillWallet(_ app: AppModel) {
        app.wallet = WalletInfo(balance: 612_000, freeAvailable: false,
                                estimates: ["summary": 171_000, "ask": 137_000, "cards": 171_000, "quiz": 206_000, "outline": 171_000, "ocr": 14_000],
                                packages: [("w_50k", "شارژ ۵۰٬۰۰۰ تومان", 500_000), ("w_100k", "شارژ ۱۰۰٬۰۰۰ تومان", 1_000_000),
                                           ("w_250k", "شارژ ۲۵۰٬۰۰۰ تومان", 2_500_000)])
        app.walletLoaded = true
    }

    static var walletLines: [WalletLine] {
        [WalletLine(rial: 1_000_000, note: "شارژِ کیف‌پول", kind: "topup", at: Date().addingTimeInterval(-86400 * 2)),
         WalletLine(rial: -58_000, note: "خلاصه", kind: "debit", at: Date().addingTimeInterval(-7200)),
         WalletLine(rial: -12_000, note: "پرسش از منابع", kind: "debit", at: Date().addingTimeInterval(-3600))]
    }

    @MainActor static func fillStore(_ s: Store) {
        var b = Notebook(title: "زیست‌شناسیِ یازدهم — فتوسنتز")
        b.id = bookId; b.emoji = "🌿"
        b.sources = [
            Source(id: "d1", title: "فصل ۶ — از انرژی به ماده", kind: "pdf", pages: 24, chars: 41_000, preview: "گیاهان با استفاده از انرژیِ نور خورشید، کربن‌دی‌اکسید و آب را به قند تبدیل می‌کنند…"),
            Source(id: "d2", title: "فتوسنتز — ویکی‌پدیا", kind: "url", pages: 1, chars: 23_000, preview: "فتوسنتز فرایندی زیست‌شیمیایی است که طی آن جانداران فتوسنتزکننده…"),
            Source(id: "d3", title: "جزوهٔ کلاس — هفتهٔ سوم", kind: "scan", pages: 6, chars: 9_000, preview: "واکنش‌های وابسته به نور در تیلاکوئید…"),
        ]
        b.summary = Summary(title: "فتوسنتز؛ تبدیلِ نور به غذا",
                            summary: "فتوسنتز فرایندی است که گیاهان، جلبک‌ها و سیانوباکتری‌ها با آن انرژیِ نورِ خورشید را به انرژیِ شیمیایی تبدیل می‌کنند. این فرایند در کلروپلاست و در دو مرحله انجام می‌شود: واکنش‌های وابسته به نور در غشای تیلاکوئید که ATP و NADPH می‌سازند و اکسیژن آزاد می‌کنند، و چرخهٔ کالوین در بستره که کربن‌دی‌اکسید را به قند تبدیل می‌کند.\n\nشدتِ فتوسنتز به نور، دما، آب و غلظتِ کربن‌دی‌اکسید بستگی دارد و تقریباً همهٔ اکسیژنِ هوای زمین حاصلِ همین فرایند است.",
                            points: [Point(text: "کلروفیل بیشتر نورِ آبی و قرمز را جذب می‌کند و نورِ سبز را بازتاب می‌دهد.", source: 1, page: 4),
                                     Point(text: "اکسیژنِ آزادشده از شکستنِ مولکولِ آب در واکنش‌های نوری می‌آید.", source: 1, page: 7),
                                     Point(text: "چرخهٔ کالوین به نور نیاز مستقیم ندارد ولی از ATP و NADPH ِ مرحلهٔ نوری استفاده می‌کند.", source: 3, page: 2)],
                            terms: [Term(term: "تیلاکوئید (Thylakoid)", meaning: "کیسه‌های غشاییِ درونِ کلروپلاست؛ محلِ واکنش‌های نوری"),
                                    Term(term: "روبیسکو (RuBisCO)", meaning: "آنزیمِ تثبیتِ کربن در چرخهٔ کالوین")],
                            questions: ["چرا برگ‌ها سبز دیده می‌شوند؟", "فرقِ واکنش‌های نوری و چرخهٔ کالوین چیست؟"])
        b.chat = [QA(q: "چرا برگ‌ها سبز دیده می‌شوند؟",
                     a: "چون سبزینه (کلروفیل) بیشترِ نورِ آبی و قرمز را جذب می‌کند و نورِ سبز را بازتاب می‌دهد [۱:ص۴]. برای همین بخش‌هایی از گیاه که کلروفیل ندارند، مثلِ گلبرگ‌های رنگی، فتوسنتز هم نمی‌کنند [۲].",
                     cites: [Cite(source: 1, page: 4, quote: "مولکول‌های سبزینه بیشتر نور آبی و قرمز را جذب و نور سبز را بازتاب می‌دهند."),
                             Cite(source: 2, page: 0, quote: "بخش‌هایی از گیاه که سبزینه ندارند فتوسنتز انجام نمی‌دهند.")],
                     followups: ["رنگیزه‌های دیگرِ گیاه کدام‌اند؟", "چرا برگ‌ها در پاییز زرد می‌شوند؟"])]
        b.cards = [FlashCard(q: "محلِ انجامِ واکنش‌های وابسته به نور کجاست؟", a: "غشای تیلاکوئید در کلروپلاست", page: 6),
                   FlashCard(q: "محصولاتِ مرحلهٔ نوری چیست؟", a: "ATP، NADPH و اکسیژن", page: 7)]
        b.quiz = [Question(q: "اکسیژنِ آزادشده در فتوسنتز از کدام مولکول می‌آید؟", options: ["کربن‌دی‌اکسید", "آب", "گلوکز", "ATP"], answer: 1,
                           why: "در واکنش‌های نوری مولکولِ آب شکسته و اکسیژن آزاد می‌شود.", page: 7),
                  Question(q: "چرخهٔ کالوین در کدام بخشِ کلروپلاست انجام می‌شود؟", options: ["تیلاکوئید", "غشای بیرونی", "بستره (استروما)", "هسته"], answer: 2,
                           why: "چرخهٔ کالوین در بستره انجام می‌شود.", page: 9)]
        b.outline = [OutlineNode(text: "فتوسنتز", children: [
            OutlineNode(text: "واکنش‌های وابسته به نور", children: [OutlineNode(text: "جذبِ نور با کلروفیل", children: []), OutlineNode(text: "شکستنِ آب و آزادشدنِ اکسیژن", children: [])]),
            OutlineNode(text: "چرخهٔ کالوین", children: [OutlineNode(text: "تثبیتِ کربن با روبیسکو", children: []), OutlineNode(text: "ساختِ قند", children: [])]),
            OutlineNode(text: "عواملِ مؤثر", children: [OutlineNode(text: "نور، دما، آب، CO₂", children: [])])])]
        var c = Notebook(title: "حقوقِ تجارت — اسناد تجاری"); c.emoji = "⚖️"
        c.sources = [Source(id: "d4", title: "قانون تجارت — مواد ۲۲۳ تا ۳۲۰", kind: "pdf", pages: 31, chars: 52_000, preview: "")]
        c.updated = Date().addingTimeInterval(-86400)
        var d = Notebook(title: "کتاب «عادت‌های اتمی»"); d.emoji = "🧠"
        d.sources = [Source(id: "d5", title: "Atomic Habits — summary", kind: "url", pages: 1, chars: 18_000, preview: "")]
        d.updated = Date().addingTimeInterval(-86400 * 3)
        s.books = [b, c, d]
    }
}
