import SwiftUI
import UniformTypeIdentifiers

enum NbSection: String, CaseIterable, Identifiable {
    case sources, summary, ask, cards, quiz, outline
    var id: String { rawValue }
    var title: String {
        switch self { case .sources: return "منابع"; case .summary: return "خلاصه"; case .ask: return "پرسش"
        case .cards: return "فلش‌کارت"; case .quiz: return "آزمون"; case .outline: return "سرفصل‌ها" }
    }
    var icon: String {
        switch self { case .sources: return "tray.full.fill"; case .summary: return "text.alignright"; case .ask: return "questionmark.bubble.fill"
        case .cards: return "rectangle.on.rectangle.angled"; case .quiz: return "checklist"; case .outline: return "list.bullet.indent" }
    }
}

struct NotebookView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var store: Store
    let id: UUID
    @State private var section: NbSection = Demo.section
    @State private var busy: String?
    @State private var adding = false
    @State private var renaming = false
    @State private var newTitle = ""

    private var book: Notebook? { store.book(id) }

    var body: some View {
        Group {
            if let b = book {
                VStack(spacing: 0) {
                    tabs(b)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if b.sources.isEmpty && section != .sources {
                                EmptyState(icon: "tray", text: "اول یک منبع اضافه کن (PDF، لینک یا متن).")
                                PrimaryButton(title: "افزودنِ منبع", icon: "plus") { adding = true }
                            } else {
                                switch section {
                                case .sources: SourcesSection(book: b, adding: $adding)
                                case .summary: SummarySection(book: b, busy: $busy, run: run)
                                case .ask: AskSection(book: b, busy: $busy, run: run)
                                case .cards: CardsSection(book: b, busy: $busy, run: run)
                                case .quiz: QuizSection(book: b, busy: $busy, run: run)
                                case .outline: OutlineSection(book: b, busy: $busy, run: run)
                                }
                            }
                        }
                        .padding(16).padding(.bottom, 30)
                    }
                }
                .navigationTitle(b.emoji + " " + b.title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button { newTitle = b.title; renaming = true } label: { Label("تغییرِ نام", systemImage: "pencil") }
                            Button { adding = true } label: { Label("افزودنِ منبع", systemImage: "plus") }
                        } label: { Image(systemName: "ellipsis.circle") }
                    }
                }
                .sheet(isPresented: $adding) { AddSourceSheet(bookId: id) { section = .summary } }
                .alert("نامِ دفترچه", isPresented: $renaming) {
                    TextField("نام", text: $newTitle)
                    Button("ذخیره") { let t = newTitle.trimmingCharacters(in: .whitespaces); if !t.isEmpty { store.edit(id) { $0.title = t } } }
                    Button("انصراف", role: .cancel) {}
                }
            } else {
                EmptyState(icon: "questionmark.folder", text: "این دفترچه پیدا نشد.")
            }
        }
        .background(Backdrop())
    }

    private func tabs(_ b: Notebook) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(NbSection.allCases) { s in
                    Button { Haptic.tap(); withAnimation(.spring(response: 0.3)) { section = s } } label: {
                        Label(s.title, systemImage: s.icon).font(Theme.font(13, bold: true))
                            .foregroundColor(section == s ? .white : Theme.text)
                            .padding(.horizontal, 13).padding(.vertical, 8)
                            .background(Capsule().fill(section == s ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Theme.surface)))
                            .overlay(Capsule().stroke(section == s ? .clear : Theme.stroke))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }

    /// اجرای یک کارِ هوشمند روی همهٔ منابعِ دفترچه.
    func run(_ kind: String, _ extra: [String: Any], _ apply: @escaping ([String: Any]) -> Void) async {
        guard let b = book, busy == nil, !Demo.on else { return }
        busy = kind
        defer { busy = nil }
        do {
            let r = try await Api.shared.run(kind, sources: b.sourceIds, extra: extra)
            apply(r)
            Haptic.success()
            app.charged(Parse.cost(r))
        } catch let e as ApiError where e.expired {
            app.say("متنِ منابع روی سرور منقضی شده؛ منابع را دوباره اضافه کن.")
            store.edit(id) { $0.sources = [] }
            section = .sources
        } catch {
            app.handle(error)
        }
    }
}

// MARK: - منابع

struct SourcesSection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var adding: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PrimaryButton(title: "افزودنِ منبع", icon: "plus") { adding = true }
            Text("PDFِ متنی، لینکِ مقاله و متن رایگان اضافه می‌شوند. هر دفترچه تا ۱۰ منبع.")
                .font(Theme.font(11.5)).foregroundColor(Theme.muted)
            ForEach(Array(book.sources.enumerated()), id: \.element.id) { i, s in
                HStack(alignment: .top, spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(systemName: s.icon).font(.system(size: 17, weight: .semibold)).foregroundColor(.white)
                            .frame(width: 42, height: 42).background(RoundedRectangle(cornerRadius: 12).fill(Theme.gradient))
                        Text(Fmt.num(i + 1)).font(Theme.font(10, bold: true)).foregroundColor(Theme.gradC)
                            .frame(width: 18, height: 18).background(Circle().fill(.white)).offset(x: 5, y: 5)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(s.title).font(Theme.font(14, bold: true)).foregroundColor(Theme.text).lineLimit(2)
                        Text(s.sizeText).font(Theme.font(11.5)).foregroundColor(Theme.muted)
                        if !s.preview.isEmpty {
                            Text(s.preview.replacingOccurrences(of: "\n", with: " ")).font(Theme.font(12)).foregroundColor(Theme.muted).lineLimit(2)
                        }
                    }
                    Spacer()
                    Button(role: .destructive) {
                        Task { await Api.shared.deleteSource(s.id) }
                        store.edit(book.id) { $0.sources.removeAll { $0.id == s.id } }
                    } label: { Image(systemName: "trash").font(.system(size: 14)) }
                }
                .card(radius: 16, padding: 12)
            }
        }
    }
}

struct AddSourceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var store: Store
    let bookId: UUID
    var added: () -> Void
    @State private var mode = 0
    @State private var url = ""
    @State private var text = ""
    @State private var title = ""
    @State private var picking = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("", selection: $mode) { Text("PDF").tag(0); Text("لینک").tag(1); Text("متن").tag(2) }.pickerStyle(.segmented)
                    switch mode {
                    case 0:
                        InfoBlock(title: "فایلِ PDF", icon: "doc.fill") {
                            Text("کتاب، جزوه، مقاله یا گزارش (تا ۲۵ مگابایت). PDFِ اسکن‌شده هم خوانده می‌شود (هزینهٔ کمِ خواندن برای هر صفحه).")
                                .font(Theme.font(12.5)).foregroundColor(Theme.muted).fixedSize(horizontal: false, vertical: true)
                        }
                        PrimaryButton(title: busy ? "در حالِ خواندنِ فایل…" : "انتخابِ فایل", icon: "folder.fill", busy: busy) { picking = true }
                    case 1:
                        TextField("https://…", text: $url).font(.system(size: 15)).keyboardType(.URL).textInputAutocapitalization(.never)
                            .autocorrectionDisabled().environment(\.layoutDirection, .leftToRight)
                            .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.stroke))
                        Text("مقاله، صفحهٔ ویکی‌پدیا، خبر یا لینکِ مستقیمِ PDF. صفحه‌هایی که ورود می‌خواهند خوانده نمی‌شوند.")
                            .font(Theme.font(12)).foregroundColor(Theme.muted)
                        PrimaryButton(title: "افزودن", icon: "link", busy: busy, disabled: !url.hasPrefix("http")) { Task { await add(kind: "url") } }
                    default:
                        TextField("عنوان (اختیاری)", text: $title).font(Theme.font(14))
                            .padding(12).background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                        TextEditor(text: $text).font(Theme.font(14)).frame(minHeight: 200).scrollContentBackground(.hidden)
                            .padding(8).background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.stroke))
                        HStack {
                            Button { if let p = UIPasteboard.general.string { text = p } } label: { Label("چسباندن", systemImage: "doc.on.clipboard") }
                            Spacer()
                            Text(Fmt.num(text.count) + " نویسه").foregroundColor(Theme.muted)
                        }
                        .font(Theme.font(12, bold: true))
                        PrimaryButton(title: "افزودن", icon: "plus", busy: busy, disabled: text.count < 50) { Task { await add(kind: "text") } }
                    }
                }
                .padding(16)
            }
            .background(Backdrop())
            .navigationTitle("افزودنِ منبع").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf]) { r in
                guard case .success(let u) = r else { return }
                let ok = u.startAccessingSecurityScopedResource()
                defer { if ok { u.stopAccessingSecurityScopedResource() } }
                guard let d = try? Data(contentsOf: u) else { return }
                if d.count > 25_000_000 { app.say("فایل بیش از ۲۵ مگابایت است."); return }
                Task { await add(kind: "pdf", pdf: d, name: u.deletingPathExtension().lastPathComponent) }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func add(kind: String, pdf: Data? = nil, name: String = "") async {
        guard (store.book(bookId)?.sources.count ?? 0) < 10 else { app.say("هر دفترچه حداکثر ۱۰ منبع دارد."); return }
        busy = true
        defer { busy = false }
        do {
            let r = try await Api.shared.addSource(kind: kind, pdf: pdf, url: url.trimmingCharacters(in: .whitespaces),
                                                   text: kind == "text" ? text : "", title: kind == "pdf" ? name : title)
            let s = Parse.source(r)
            guard !s.id.isEmpty else { app.say("منبع اضافه نشد."); return }
            store.edit(bookId) { $0.sources.append(s) }
            Haptic.success()
            app.charged(Parse.cost(r))
            dismiss()
            added()
        } catch { app.handle(error) }
    }
}

// MARK: - خلاصه

struct RunButton: View {
    @EnvironmentObject private var app: AppModel
    let title: String
    let icon: String
    let kind: String
    let busy: String?
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PrimaryButton(title: busy == kind ? "در حالِ کار…" : title, icon: icon, busy: busy == kind, disabled: busy != nil, action: action)
            HStack(spacing: 6) {
                Image(systemName: app.wallet.freeAvailable ? "gift.fill" : "info.circle")
                Text(app.wallet.freeAvailable ? "اولین کارت رایگان است (برای منابعِ تا حدودِ ۲۵ صفحه)."
                     : "هزینه به حجمِ منابع بستگی دارد و فقط هزینهٔ واقعی کم می‌شود.")
            }
            .font(Theme.font(11.5)).foregroundColor(Theme.muted)
        }
    }
}

struct SummarySection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var busy: String?
    let run: (String, [String: Any], @escaping ([String: Any]) -> Void) async -> Void
    @State private var length = "medium"
    @State private var pdf: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("", selection: $length) { Text("کوتاه").tag("short"); Text("متوسط").tag("medium"); Text("مفصل").tag("long") }.pickerStyle(.segmented)
            RunButton(title: book.summary == nil ? "خلاصه کن" : "خلاصهٔ تازه", icon: "sparkles", kind: "summary", busy: busy) {
                Task { await run("summary", ["length": length]) { r in store.edit(book.id) { $0.summary = Parse.summary(r, length: length) } } }
            }
            if busy == "summary" { ThinkingCard(title: "منابع را می‌خوانم و خلاصه می‌کنم…") }
            if let s = book.summary {
                VStack(alignment: .leading, spacing: 10) {
                    Text(s.title).font(Theme.font(17, bold: true)).foregroundColor(Theme.text)
                    Text(s.summary).font(Theme.font(14.5)).foregroundColor(Theme.text).lineSpacing(6).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .card()
                if !s.points.isEmpty {
                    InfoBlock(title: "نکته‌های کلیدی", icon: "star.fill", tint: Theme.gradA) {
                        ForEach(Array(s.points.enumerated()), id: \.offset) { _, p in
                            HStack(alignment: .top, spacing: 8) {
                                Circle().fill(Theme.gradB).frame(width: 6, height: 6).padding(.top, 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.text).font(Theme.font(13.5)).foregroundColor(Theme.text).fixedSize(horizontal: false, vertical: true)
                                    let c = Fmt.cite(p.source, p.page, many: book.sources.count > 1)
                                    if !c.isEmpty { Text(c).font(Theme.font(11)).foregroundColor(Theme.primary) }
                                }
                            }
                        }
                    }
                }
                if !s.terms.isEmpty {
                    InfoBlock(title: "واژه‌نامه", icon: "character.book.closed.fill") {
                        ForEach(Array(s.terms.enumerated()), id: \.offset) { _, t in
                            (Text(t.term + ": ").font(Theme.font(13.5, bold: true)) + Text(t.meaning).font(Theme.font(13.5)))
                                .foregroundColor(Theme.text).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                HStack(spacing: 10) {
                    SecondaryButton(title: "کپی", icon: "doc.on.doc") { UIPasteboard.general.string = plain(s) }
                    SecondaryButton(title: "PDF", icon: "doc.fill") { pdf = Html.pdf(Html.doc(title: s.title, text: plain(s), rtl: true), name: s.title) }
                }
            }
        }
        .sheet(item: $pdf) { u in ShareSheet(items: [u]) }
    }

    private func plain(_ s: Summary) -> String {
        var t = s.summary
        if !s.points.isEmpty { t += "\n\nنکته‌های کلیدی:\n" + s.points.map { "• " + $0.text }.joined(separator: "\n") }
        if !s.terms.isEmpty { t += "\n\nواژه‌نامه:\n" + s.terms.map { "• \($0.term): \($0.meaning)" }.joined(separator: "\n") }
        return t
    }
}

// MARK: - پرسش

struct AskSection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var busy: String?
    let run: (String, [String: Any], @escaping ([String: Any]) -> Void) async -> Void
    @State private var q = ""

    private var suggestions: [String] {
        let s = book.summary?.questions ?? []
        return s.isEmpty ? ["مهم‌ترین نتیجه‌گیریِ این منابع چیست؟", "این مطلب را برای یک نوجوان ساده توضیح بده", "چه نکته‌هایی احتمالاً در امتحان می‌آید؟"] : s
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if book.chat.isEmpty {
                Text("هر سؤالی از منابعت بپرس؛ پاسخ فقط از همین منابع با ارجاع به صفحه می‌آید.")
                    .font(Theme.font(13)).foregroundColor(Theme.muted)
                Flow(spacing: 8) { ForEach(suggestions, id: \.self) { s in Chip(text: s) { q = s } } }
            }
            ForEach(book.chat) { m in qaView(m) }
            if busy == "ask" { WaitCard(text: "در منابع می‌گردم…") }
            HStack(spacing: 8) {
                TextField("سؤالت را بنویس…", text: $q, axis: .vertical).font(Theme.font(15)).lineLimit(1...4)
                    .padding(10).background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.stroke))
                Button { send() } label: {
                    Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                        .frame(width: 42, height: 42).background(Circle().fill(Theme.gradient))
                }
                .disabled(q.trimmingCharacters(in: .whitespaces).count < 2 || busy != nil)
            }
            if !book.chat.isEmpty {
                Button("پاک کردنِ گفت‌وگو", role: .destructive) { store.edit(book.id) { $0.chat = [] } }.font(Theme.font(12.5))
            }
        }
    }

    private func send() {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 2 else { return }
        let hist = book.chat.suffix(3).flatMap { [["role": "user", "text": $0.q], ["role": "assistant", "text": $0.a]] }
        q = ""
        Task { await run("ask", ["question": t, "history": hist]) { r in store.edit(book.id) { $0.chat.append(Parse.qa(t, r)) } } }
    }

    private func qaView(_ m: QA) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(m.q).font(Theme.font(14, bold: true)).foregroundColor(.white).padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gradient))
                Spacer(minLength: 30)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(m.a).font(Theme.font(14.5)).foregroundColor(Theme.text).lineSpacing(5).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if !m.cites.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(m.cites.prefix(4).enumerated()), id: \.offset) { _, c in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "quote.opening").font(.system(size: 10)).foregroundColor(Theme.primary).padding(.top, 4)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.quote).font(Theme.font(12)).foregroundColor(Theme.muted).fixedSize(horizontal: false, vertical: true)
                                    let s = Fmt.cite(c.source, c.page, many: book.sources.count > 1)
                                    if !s.isEmpty { Text(s).font(Theme.font(10.5, bold: true)).foregroundColor(Theme.primary) }
                                }
                            }
                        }
                    }
                    .padding(10).background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface2.opacity(0.6)))
                }
                if !m.followups.isEmpty && m.id == book.chat.last?.id {
                    Flow(spacing: 6) { ForEach(m.followups, id: \.self) { f in Chip(text: f) { q = f } } }
                }
            }
            .card(radius: 16, padding: 12)
        }
    }
}

// MARK: - فلش‌کارت

struct CardsSection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var busy: String?
    let run: (String, [String: Any], @escaping ([String: Any]) -> Void) async -> Void
    @State private var i = 0
    @State private var flipped = false
    @State private var count = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if book.cards.isEmpty || busy == "cards" {
                Stepper("تعداد: " + Fmt.num(count), value: $count, in: 6...30, step: 2).font(Theme.font(14))
                RunButton(title: "ساختِ فلش‌کارت", icon: "rectangle.on.rectangle.angled", kind: "cards", busy: busy) { make() }
                if busy == "cards" { ThinkingCard(title: "کارت‌های مرور را می‌سازم…") }
            } else {
                let c = book.cards[min(i, book.cards.count - 1)]
                Text("کارتِ " + Fmt.num(i + 1) + " از " + Fmt.num(book.cards.count)).font(Theme.font(12.5, bold: true)).foregroundColor(Theme.muted)
                Button { Haptic.tap(); withAnimation(.spring(response: 0.4)) { flipped.toggle() } } label: {
                    VStack(spacing: 12) {
                        Text(flipped ? "پاسخ" : "پرسش").font(Theme.font(12, bold: true)).foregroundColor(flipped ? Theme.gradA : Theme.primary)
                        Text(flipped ? c.a : c.q).font(Theme.font(flipped ? 16 : 18, bold: !flipped)).foregroundColor(Theme.text)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        if flipped && c.page > 0 { Text("ص " + Fmt.num(c.page)).font(Theme.font(11)).foregroundColor(Theme.muted) }
                        if !flipped { Text("برای دیدنِ پاسخ بزن").font(Theme.font(11)).foregroundColor(Theme.muted) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 240).padding(20)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(flipped ? Theme.gradA : Theme.primary.opacity(0.4), lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
                }
                .buttonStyle(PressStyle(scale: 0.98))
                HStack(spacing: 10) {
                    SecondaryButton(title: "قبلی", icon: "chevron.right") { move(-1) }
                    SecondaryButton(title: "بعدی", icon: "chevron.left") { move(1) }
                }
                Button("ساختِ دستهٔ تازه") { store.edit(book.id) { $0.cards = [] }; i = 0 }.font(Theme.font(12.5))
            }
        }
    }

    private func move(_ d: Int) {
        guard !book.cards.isEmpty else { return }
        flipped = false
        i = (i + d + book.cards.count) % book.cards.count
    }

    private func make() {
        Task { await run("cards", ["count": count]) { r in i = 0; flipped = false; store.edit(book.id) { $0.cards = Parse.cards(r) } } }
    }
}

// MARK: - آزمون

struct QuizSection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var busy: String?
    let run: (String, [String: Any], @escaping ([String: Any]) -> Void) async -> Void
    @State private var picks: [Int: Int] = Demo.on ? [0: 1] : [:]
    @State private var count = 8

    private var score: Int { book.quiz.enumerated().filter { picks[$0.offset] == $0.element.answer }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if book.quiz.isEmpty || busy == "quiz" {
                Stepper("تعدادِ سؤال: " + Fmt.num(count), value: $count, in: 4...20, step: 2).font(Theme.font(14))
                RunButton(title: "ساختِ آزمون", icon: "checklist", kind: "quiz", busy: busy) {
                    Task { await run("quiz", ["count": count]) { r in picks = [:]; store.edit(book.id) { $0.quiz = Parse.quiz(r) } } }
                }
                if busy == "quiz" { ThinkingCard(title: "سؤال‌ها را طراحی می‌کنم…") }
            } else {
                if picks.count == book.quiz.count {
                    Label("نمره: " + Fmt.num(score) + " از " + Fmt.num(book.quiz.count), systemImage: "rosette")
                        .font(Theme.font(16, bold: true)).foregroundColor(.white).frame(maxWidth: .infinity).padding(14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.gradient))
                }
                ForEach(Array(book.quiz.enumerated()), id: \.offset) { n, q in question(n, q) }
                HStack(spacing: 10) {
                    SecondaryButton(title: "از نو", icon: "arrow.counterclockwise") { picks = [:] }
                    SecondaryButton(title: "آزمونِ تازه", icon: "sparkles") { store.edit(book.id) { $0.quiz = [] }; picks = [:] }
                }
            }
        }
    }

    private func question(_ n: Int, _ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Fmt.num(n + 1) + ". " + q.q).font(Theme.font(14.5, bold: true)).foregroundColor(Theme.text).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(q.options.enumerated()), id: \.offset) { k, o in
                let picked = picks[n]
                let show = picked != nil
                Button { if picked == nil { Haptic.tap(); picks[n] = k } } label: {
                    HStack {
                        Text(o).font(Theme.font(13.5)).foregroundColor(Theme.text).multilineTextAlignment(.leading)
                        Spacer()
                        if show && k == q.answer { Image(systemName: "checkmark.circle.fill").foregroundColor(Theme.success) }
                        else if show && k == picked { Image(systemName: "xmark.circle.fill").foregroundColor(Theme.danger) }
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 12).fill(
                        show && k == q.answer ? Theme.success.opacity(0.12) : (show && k == picked ? Theme.danger.opacity(0.1) : Theme.surface2.opacity(0.6))))
                }
                .buttonStyle(.plain)
            }
            if picks[n] != nil && !q.why.isEmpty {
                Text(q.why + (q.page > 0 ? " (ص " + Fmt.num(q.page) + ")" : "")).font(Theme.font(12.5)).foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(radius: 16, padding: 14)
    }
}

// MARK: - سرفصل‌ها

struct OutlineSection: View {
    @EnvironmentObject private var store: Store
    let book: Notebook
    @Binding var busy: String?
    let run: (String, [String: Any], @escaping ([String: Any]) -> Void) async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RunButton(title: book.outline.isEmpty ? "ساختِ نقشهٔ سرفصل‌ها" : "نقشهٔ تازه", icon: "list.bullet.indent", kind: "outline", busy: busy) {
                Task { await run("outline", [:]) { r in store.edit(book.id) { $0.outline = Parse.outline(r) } } }
            }
            if busy == "outline" { ThinkingCard(title: "ساختارِ مطالب را درمی‌آورم…") }
            if !book.outline.isEmpty {
                VStack(alignment: .leading, spacing: 8) { ForEach(book.outline) { node($0, 0) } }.card()
            }
        }
    }

    private func node(_ n: OutlineNode, _ depth: Int) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Circle().fill(depth == 0 ? Theme.gradC : (depth == 1 ? Theme.gradB : Theme.gradA)).frame(width: depth == 0 ? 9 : 6, height: depth == 0 ? 9 : 6).padding(.top, 8)
                Text(n.text).font(Theme.font(depth == 0 ? 15 : 13.5, bold: depth == 0)).foregroundColor(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(n.children) { c in node(c, depth + 1).padding(.leading, 18) }
        })
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
