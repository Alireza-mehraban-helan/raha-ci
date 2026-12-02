import SwiftUI

@main
struct KholaseApp: App {
    @AppStorage("appearance") private var appearance = 0      // ۰ خودکار · ۱ روشن · ۲ تیره
    @StateObject private var app = AppModel.shared
    @StateObject private var store = Store.shared

    init() {
        SupportDesk.app = "kholase"
        SupportDesk.device = { Api.shared.deviceId }
        if !Demo.on { Engage.launch() }   // اسکرین‌شات: بدونِ پنجرهٔ اجازهٔ اعلان
        let ink = UIColor.dynamic(0x0D2420, 0xE6F4F0)
        let bar = UINavigationBarAppearance()
        bar.configureWithTransparentBackground()
        bar.titleTextAttributes = [.font: Theme.uiFont(16, bold: true), .foregroundColor: ink]
        bar.largeTitleTextAttributes = [.font: Theme.uiFont(28, bold: true), .foregroundColor: ink]
        let blur = UINavigationBarAppearance()
        blur.configureWithDefaultBackground()
        blur.titleTextAttributes = bar.titleTextAttributes
        blur.largeTitleTextAttributes = bar.largeTitleTextAttributes
        UINavigationBar.appearance().standardAppearance = blur
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().tintColor = UIColor.dynamic(0x0F766E, 0x5EEAD4)
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: Theme.uiFont(15)], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: Theme.uiFont(12.5, bold: true)], for: .normal)
    }

    private var scheme: ColorScheme? {
        if Demo.dark { return .dark }
        return appearance == 1 ? .light : appearance == 2 ? .dark : nil
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "fa"))
                .preferredColorScheme(scheme)
                .tint(Theme.primary)
                .onOpenURL { url in
                    if url.scheme == Pay.scheme { NotificationCenter.default.post(name: Pay.didReturn, object: url) }
                }
        }
    }
}

enum Route: Hashable {
    case book(UUID)
    case settings
}

extension View {
    func walletToolbar(_ app: AppModel) -> some View {
        toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { app.showWallet = true } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "wallet.pass.fill").font(.system(size: 13))
                        Text(app.walletLoaded ? Fmt.toman(rial: app.wallet.balance) : "کیف‌پول").font(Theme.font(12.5, bold: true))
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.surface2))
                }
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        ZStack(alignment: .top) {
            if let single = Demo.singleScreen { single } else { LibraryView() }
            if let t = app.toast {
                Toast(text: t).padding(.top, 8).transition(.move(edge: .top).combined(with: .opacity)).zIndex(2)
            }
        }
        .sheet(isPresented: $app.showWallet) {
            NavigationStack {
                WalletView().toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("بستن") { app.showWallet = false } }
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .alert("موجودی کافی نیست", isPresented: Binding(get: { app.lowBalance != nil }, set: { if !$0 { app.lowBalance = nil } })) {
            Button("شارژِ کیف‌پول") { app.lowBalance = nil; app.showWallet = true }
            Button("بعداً", role: .cancel) { app.lowBalance = nil }
        } message: {
            if let e = app.lowBalance, e.need > 0 {
                Text("برای این کار حداکثر \(Fmt.toman(rial: e.need)) لازم است و فقط هزینهٔ واقعی کم می‌شود. موجودیِ فعلی: \(Fmt.toman(rial: app.wallet.balance)).")
            } else {
                Text("برای ادامه، کیف‌پول را شارژ کن. هزینهٔ هر کار به‌اندازهٔ مصرفِ واقعی است.")
            }
        }
        .task { await app.refreshWallet() }
    }
}

/// صفحهٔ اصلی: دفترچه‌ها.
struct LibraryView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var store: Store
    @State private var path = NavigationPath()
    @State private var naming = false
    @State private var newTitle = ""

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hero
                    if store.books.isEmpty {
                        EmptyState(icon: "books.vertical.fill", text: "هنوز دفترچه‌ای نساخته‌ای.\nبرای هر درس، کتاب یا پروژه یک دفترچه بساز.")
                    } else {
                        SectionTitle(text: "دفترچه‌های من")
                        ForEach(store.books) { b in
                            NavigationLink(value: Route.book(b.id)) { BookRow(book: b) }
                                .buttonStyle(PressStyle(scale: 0.98))
                                .contextMenu { Button(role: .destructive) { store.remove(b.id) } label: { Label("حذفِ دفترچه", systemImage: "trash") } }
                        }
                    }
                }
                .padding(16).padding(.bottom, 24)
            }
            .background(Backdrop())
            .navigationTitle("خلاصه‌یار")
            .walletToolbar(app)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { NavigationLink(value: Route.settings) { Image(systemName: "gearshape") } }
            }
            .navigationDestination(for: Route.self) { r in
                switch r {
                case .book(let id): NotebookView(id: id)
                case .settings: SettingsView()
                }
            }
            .alert("دفترچهٔ تازه", isPresented: $naming) {
                TextField("مثلاً «زیست‌شناسیِ یازدهم»", text: $newTitle)
                Button("ساختن") {
                    let t = newTitle.trimmingCharacters(in: .whitespaces)
                    let b = store.create(t.isEmpty ? "دفترچهٔ " + Fmt.num(store.books.count + 1) : t)
                    newTitle = ""
                    path.append(Route.book(b.id))
                }
                Button("انصراف", role: .cancel) { newTitle = "" }
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("هر چیزی را بخوان، بفهم و به خاطر بسپار").font(Theme.font(19, bold: true)).foregroundColor(.white)
            Text("PDF، لینک یا متن را اضافه کن؛ خلاصه، پرسش‌وپاسخ با ارجاع به صفحه، فلش‌کارت و آزمون بگیر.")
                .font(Theme.font(13)).foregroundColor(.white.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
            Button { Haptic.tap(); naming = true } label: {
                Label("دفترچهٔ تازه", systemImage: "plus").font(Theme.font(14.5, bold: true)).foregroundColor(Theme.gradC)
                    .padding(.horizontal, 18).padding(.vertical, 10).background(Capsule().fill(.white))
            }
            .buttonStyle(PressStyle())
            if app.wallet.freeAvailable {
                Label("اولین کارت رایگان است", systemImage: "gift.fill").font(Theme.font(12, bold: true)).foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.gradient))
        .shadow(color: Theme.gradC.opacity(0.3), radius: 18, x: 0, y: 10)
    }
}

struct BookRow: View {
    let book: Notebook
    var body: some View {
        HStack(spacing: 12) {
            Text(book.emoji).font(.system(size: 28)).frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface2))
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title).font(Theme.font(15, bold: true)).foregroundColor(Theme.text).lineLimit(1)
                Text(book.sources.isEmpty ? "بدونِ منبع" : Fmt.num(book.sources.count) + " منبع · " + Fmt.jalali(book.updated))
                    .font(Theme.font(12)).foregroundColor(Theme.muted)
                HStack(spacing: 6) {
                    if book.summary != nil { Pill(text: "خلاصه", icon: "text.alignright") }
                    if !book.cards.isEmpty { Pill(text: Fmt.num(book.cards.count) + " کارت", icon: "rectangle.on.rectangle") }
                    if !book.chat.isEmpty { Pill(text: Fmt.num(book.chat.count) + " پرسش", icon: "questionmark.bubble") }
                }
            }
            Spacer()
            Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.muted)
        }
        .card(radius: 18, padding: 12)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @AppStorage("appearance") private var appearance = 0

    var body: some View {
        Form {
            Section("ظاهر") {
                Picker("تم", selection: $appearance) { Text("خودکار").tag(0); Text("روشن").tag(1); Text("تیره").tag(2) }.pickerStyle(.segmented)
            }
            Section("کیف‌پول") { Button("کیف‌پول و شارژ") { app.showWallet = true } }
            Section {
                Text("متنِ منابع برای پرسش‌های بعدی ۳۰ روز پس از آخرین استفاده روی سرور می‌ماند و بعد خودکار پاک می‌شود؛ با حذفِ منبع یا دفترچه همان لحظه پاک می‌شود. خلاصه‌ها، کارت‌ها و پرسش‌ها فقط روی همین گوشی‌اند. پاسخ‌ها فقط از منابعِ خودت ساخته می‌شوند، ولی برای کارهای مهم با منبع مقایسه کن.")
                    .font(Theme.font(12)).foregroundColor(Theme.muted)
                NavigationLink(destination: SupportListView()) { Label("پشتیبانی و گزارش مشکل", systemImage: "headphones") }
                EngageToggle()
            }
        }
        .font(Theme.font(14))
        .navigationTitle("تنظیمات").navigationBarTitleDisplayMode(.inline)
    }
}
