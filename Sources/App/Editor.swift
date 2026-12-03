import CoreImage
import CoreImage.CIFilterBuiltins
import Photos
import SwiftUI
import UIKit
import Vision

extension UIImage {
    /// چرخشِ EXIF را اعمال می‌کند و اندازه را حداکثر ۱۶۰۰ پیکسل می‌کند.
    func normalized(max side: CGFloat = 1600) -> UIImage {
        let k = min(1, side / max(size.width, size.height))
        let sz = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: sz, format: f).image { _ in draw(in: CGRect(origin: .zero, size: sz)) }
    }
}

/// پردازش روی خودِ گوشی: حذفِ پس‌زمینه (Vision، iOS ۱۷+)، حاشیهٔ سفید، نوشته، خروجیِ ۵۱۲×۵۱۲ PNG.
enum StickerMaker {
    static let ctx = CIContext()

    static func cutout(_ img: UIImage) async -> UIImage? {
        guard #available(iOS 17.0, *), let cg = img.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            let req = VNGenerateForegroundInstanceMaskRequest()
            let h = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try h.perform([req])
                guard let r = req.results?.first else { return nil }
                let buf = try r.generateMaskedImage(ofInstances: r.allInstances, from: h, croppedToInstancesExtent: true)
                let ci = CIImage(cvPixelBuffer: buf)
                guard let out = StickerMaker.ctx.createCGImage(ci, from: ci.extent) else { return nil }
                return UIImage(cgImage: out)
            } catch { return nil }
        }.value
    }

    static func outline(_ img: UIImage, radius: CGFloat) -> UIImage {
        guard radius > 0, let cg = img.cgImage else { return img }
        let pad = radius * 2 + 4
        var ci = CIImage(cgImage: cg).transformed(by: CGAffineTransform(translationX: pad, y: pad))
        let canvas = CGRect(x: 0, y: 0, width: CGFloat(cg.width) + pad * 2, height: CGFloat(cg.height) + pad * 2)
        ci = ci.composited(over: CIImage(color: .clear).cropped(to: canvas))
        let white = ci.applyingFilter("CIColorMatrix", ["inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                                                       "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                                                       "inputBiasVector": CIVector(x: 1, y: 1, z: 1, w: 0)])
        let grown = white.applyingFilter("CIMorphologyMaximum", ["inputRadius": radius]).cropped(to: canvas)
        let out = ci.composited(over: grown)
        guard let r = ctx.createCGImage(out, from: canvas) else { return img }
        return UIImage(cgImage: r)
    }

    static func render(_ img: UIImage, text: String, color: UIColor, top: Bool, size: CGFloat = 512) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: f).image { _ in
            let hasText = !text.trimmingCharacters(in: .whitespaces).isEmpty
            let textH: CGFloat = hasText ? 110 : 0
            let box = CGRect(x: 16, y: 16 + (top ? textH : 0), width: size - 32, height: size - 32 - textH)
            let k = min(box.width / img.size.width, box.height / img.size.height)
            let w = img.size.width * k, h = img.size.height * k
            img.draw(in: CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h))
            if hasText {
                let p = NSMutableParagraphStyle(); p.alignment = .center; p.baseWritingDirection = .rightToLeft
                let font = Fa.uiFont(64, bold: true)
                let rect = CGRect(x: 10, y: top ? 14 : size - textH - 8, width: size - 20, height: textH)
                for (stroke, fill) in [(CGFloat(14), UIColor.white), (CGFloat(0), color)] {
                    var a: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: p, .foregroundColor: fill]
                    if stroke > 0 { a[.strokeColor] = UIColor.white; a[.strokeWidth] = stroke }
                    NSAttributedString(string: text, attributes: a).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
                }
            }
        }
    }
}

struct EditorView: View {
    let source: UIImage
    @Environment(\.dismiss) private var dismiss
    @StateObject private var lib = Library.shared
    @State private var cut: UIImage?
    @State private var removeBg = true
    @State private var border: Double = 10
    @State private var text = Demo.on ? "سلام رفیق!" : ""
    @State private var color = Color(hex: 0x111827)
    @State private var top = false
    @State private var result: UIImage?
    @State private var busy = true
    @State private var saved = false
    private let colors: [Color] = [Color(hex: 0x111827), Color(hex: 0xDB2777), Color(hex: 0x2563EB), Color(hex: 0x16A34A), Color(hex: 0xF59E0B), Color(hex: 0xDC2626), .white]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        Checker().clipShape(RoundedRectangle(cornerRadius: 24))
                        if let r = result { Image(uiImage: r).resizable().scaledToFit().padding(10) }
                        if busy { ProgressView().scaleEffect(1.4) }
                    }
                    .aspectRatio(1, contentMode: .fit)

                    VStack(spacing: 12) {
                        Toggle(isOn: $removeBg) { Label("حذفِ پس‌زمینه", systemImage: "wand.and.stars") }
                            .disabled(cut == nil && !busy)
                        if cut == nil && !busy {
                            Text(cutoutNote).font(Fa.font(12)).foregroundColor(Theme.muted).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        VStack(alignment: .leading) {
                            Text("حاشیهٔ سفید").font(Fa.font(13, bold: true))
                            Slider(value: $border, in: 0...22, step: 1)
                        }
                    }.font(Fa.font(14)).card(14)

                    VStack(alignment: .leading, spacing: 10) {
                        TextField("نوشته روی استیکر (اختیاری)", text: $text).font(Fa.font(16)).padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.bg))
                        HStack(spacing: 10) {
                            ForEach(Array(colors.enumerated()), id: \.offset) { _, c in
                                Circle().fill(c).frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(Theme.stroke, lineWidth: 1))
                                    .overlay(Circle().stroke(Theme.primary, lineWidth: c == color ? 3 : 0).padding(-4))
                                    .onTapGesture { color = c }
                            }
                        }
                        Picker("", selection: $top) { Text("پایین").tag(false); Text("بالا").tag(true) }.pickerStyle(.segmented)
                    }.card(14)

                    BigButton(title: saved ? "ذخیره شد ✓" : "ذخیره و فرستادن", icon: "square.and.arrow.down") { save() }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("استیکرِ تازه").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
            .task { await prepare() }
            .onChange(of: removeBg) { _ in rebuild() }
            .onChange(of: border) { _ in rebuild() }
            .onChange(of: text) { _ in rebuild() }
            .onChange(of: top) { _ in rebuild() }
            .onChange(of: color) { _ in rebuild() }
            .sheet(item: $lib.lastSaved) { u in ShareSheet(items: [u]) }
        }
    }

    private var cutoutNote: String {
        if #available(iOS 17.0, *) { return "سوژه‌ای در این عکس پیدا نشد؛ عکسی با سوژهٔ واضح (آدم، حیوان یا شیء) امتحان کن." }
        return "حذفِ خودکارِ پس‌زمینه به iOS ۱۷ یا جدیدتر نیاز دارد؛ عکس با همین پس‌زمینه استیکر می‌شود."
    }

    private func prepare() async {
        busy = true
        cut = await StickerMaker.cutout(source)
        if cut == nil { removeBg = false }
        busy = false
        rebuild()
    }

    private func rebuild() {
        guard !busy else { return }
        let base = (removeBg ? cut : nil) ?? rounded(source)
        let withBorder = (removeBg && cut != nil) ? StickerMaker.outline(base, radius: CGFloat(border)) : base
        result = StickerMaker.render(withBorder, text: text, color: UIColor(color), top: top)
        saved = false
    }

    /// بدونِ حذفِ پس‌زمینه: مربعِ گوشه‌گرد.
    private func rounded(_ img: UIImage) -> UIImage {
        let s = min(img.size.width, img.size.height)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { _ in
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s), cornerRadius: s * 0.12).addClip()
            img.draw(at: CGPoint(x: (s - img.size.width) / 2, y: (s - img.size.height) / 2))
        }
    }

    private func save() {
        guard let r = result, let d = r.pngData() else { return }
        lib.add(d)
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { st in
            guard st == .authorized || st == .limited else { return }
            PHPhotoLibrary.shared().performChanges { PHAssetCreationRequest.forAsset().addResource(with: .photo, data: d, options: nil) }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        saved = true
    }
}

/// استیکرهای ساخته‌شده (PNG در پوشهٔ اسنادِ اپ).
@MainActor
final class Library: ObservableObject {
    static let shared = Library()
    @Published var items: [URL] = []
    @Published var lastSaved: URL?
    private let dir: URL = {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("stickers")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    init() { reload() }

    func reload() {
        if Demo.on { items = Demo.library(dir); return }
        let fs = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        items = fs.filter { $0.pathExtension == "png" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func add(_ png: Data) {
        let u = dir.appendingPathComponent("sticker-\(Int(Date().timeIntervalSince1970 * 1000)).png")
        try? png.write(to: u)
        reload()
        lastSaved = u
    }

    func remove(_ u: URL) { try? FileManager.default.removeItem(at: u); reload() }
}
