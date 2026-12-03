import PhotosUI
import SwiftUI
import UIKit

@main
struct StickerApp: App {
    init() {
        Kit.setup(app: "stickersaz", name: "استیکرساز", accent: Theme.primary)
        let std = UINavigationBarAppearance(); std.configureWithDefaultBackground()
        std.titleTextAttributes = [.font: Fa.uiFont(17, bold: true)]; std.largeTitleTextAttributes = [.font: Fa.uiFont(30, bold: true)]
        let edge = UINavigationBarAppearance(); edge.configureWithTransparentBackground()
        edge.titleTextAttributes = std.titleTextAttributes; edge.largeTitleTextAttributes = std.largeTitleTextAttributes
        UINavigationBar.appearance().standardAppearance = std
        UINavigationBar.appearance().scrollEdgeAppearance = edge
        UISegmentedControl.appearance().setTitleTextAttributes([.font: Fa.uiFont(13, bold: true)], for: .normal)
    }
    var body: some Scene {
        WindowGroup {
            Home().rtl().tint(Theme.primary)
                .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-dark") ? .dark : nil)
        }
    }
}

struct EditorItem: Identifiable { let id = UUID(); let image: UIImage }

struct Home: View {
    @StateObject private var lib = Library.shared
    @State private var pick: PhotosPickerItem?
    @State private var editing: EditorItem? = Demo.editor
    @State private var settings = false
    @State private var guide = false
    @State private var shareURL: URL?
    private let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    KitNoticeBar()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("از هر عکسی استیکر بساز").font(Fa.font(20, bold: true)).foregroundColor(.white)
                        Text("پس‌زمینه خودکار حذف می‌شود، حاشیهٔ سفید و نوشتهٔ فارسی هم اضافه کن؛ برای تلگرام و واتس‌اپ آماده است.")
                            .font(Fa.font(13)).foregroundColor(.white.opacity(0.92)).fixedSize(horizontal: false, vertical: true)
                        PhotosPicker(selection: $pick, matching: .images) {
                            Label("انتخابِ عکس", systemImage: "photo.on.rectangle.angled").font(Fa.font(15, bold: true)).foregroundColor(Theme.gradC)
                                .padding(.horizontal, 18).padding(.vertical, 11).background(Capsule().fill(.white))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                    .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.gradient))

                    if lib.items.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "face.smiling").font(.system(size: 44, weight: .light)).foregroundStyle(Theme.gradient)
                            Text("هنوز استیکری نساخته‌ای").font(Fa.font(14)).foregroundColor(Theme.muted)
                        }.frame(maxWidth: .infinity).padding(.vertical, 40)
                    } else {
                        HStack {
                            Text("استیکرهای من").font(Fa.font(15, bold: true))
                            Spacer()
                            Button { guide = true } label: { Label("افزودن به تلگرام", systemImage: "paperplane.fill").font(Fa.font(13, bold: true)) }
                        }
                        LazyVGrid(columns: cols, spacing: 10) {
                            ForEach(lib.items, id: \.self) { u in
                                Button { shareURL = u } label: {
                                    Image(uiImage: UIImage(contentsOfFile: u.path) ?? UIImage()).resizable().scaledToFit()
                                        .padding(8).frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                                        .background(Checker().clipShape(RoundedRectangle(cornerRadius: 16)))
                                }
                                .contextMenu {
                                    Button { shareURL = u } label: { Label("فرستادن", systemImage: "square.and.arrow.up") }
                                    Button(role: .destructive) { lib.remove(u) } label: { Label("حذف", systemImage: "trash") }
                                }
                            }
                        }
                    }
                    AdBanner(placement: "home")
                }.padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("استیکرساز")
            .toolbar { ToolbarItem(placement: .primaryAction) { Button { settings = true } label: { Image(systemName: "gearshape") } } }
            .onChange(of: pick) { it in
                guard let it else { return }
                Task {
                    if let d = try? await it.loadTransferable(type: Data.self), let img = UIImage(data: d) { editing = EditorItem(image: img.normalized()) }
                    pick = nil
                }
            }
            .fullScreenCover(item: $editing) { e in EditorView(source: e.image).rtl() }
            .sheet(item: $shareURL) { u in ShareSheet(items: [u]) }
            .sheet(isPresented: $guide) { TelegramGuide().rtl() }
            .sheet(isPresented: $settings) {
                NavigationStack { KitSettingsView(shareText: "استیکرساز؛ از هر عکسی با حذفِ خودکارِ پس‌زمینه استیکر بساز، رایگان: https://rahadata.ir/apps/stickersaz/") }.rtl()
            }
        }
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// پس‌زمینهٔ شطرنجی برای نشان‌دادنِ شفافیت.
struct Checker: View {
    var body: some View {
        Canvas { c, size in
            let s: CGFloat = 12
            for y in stride(from: 0, to: size.height, by: s) {
                for x in stride(from: 0, to: size.width, by: s) where (Int(x / s) + Int(y / s)) % 2 == 0 {
                    c.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(Color.gray.opacity(0.14)))
                }
            }
        }
        .background(Theme.surface)
    }
}

struct TelegramGuide: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("ساختِ بستهٔ استیکرِ تلگرام") {
                    Text("۱. در تلگرام به ربات ‎@Stickers پیام بده و /newpack را بفرست.")
                    Text("۲. یک نام برای بسته بنویس.")
                    Text("۳. در استیکرساز روی استیکر بزن، «فرستادن» ← تلگرام ← همان ربات (به‌صورتِ فایل).")
                    Text("۴. یک ایموجی برای استیکر بفرست و برای بقیه هم تکرار کن.")
                    Text("۵. در پایان /publish را بفرست و لینکِ بسته را برای دوستانت بفرست.")
                }
                Section("واتس‌اپ") {
                    Text("استیکر را با «فرستادن» در واتس‌اپ برای خودت بفرست؛ بعد آن را نگه دار و «افزودن به علاقه‌مندی‌ها» را بزن.")
                }
            }
            .font(Fa.font(14))
            .navigationTitle("راهنما").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
        }
    }
}
