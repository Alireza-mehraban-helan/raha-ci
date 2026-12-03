import AVFoundation
import SwiftUI
import UIKit

struct Recording: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    var name: String
    var date: Date
    var duration: Double
    var size: Int64
}

/// فایل‌ها در Documents/recordings (در برنامهٔ Files هم پیدا هستند). نام = نامِ فایل.
@MainActor
final class Recordings: ObservableObject {
    static let shared = Recordings()
    @Published var items: [Recording] = []
    let dir: URL = {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("recordings")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    init() { reload() }

    func reload() {
        if Demo.on { items = Demo.items(dir); return }
        let fs = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey, .fileSizeKey])) ?? []
        items = fs.filter { ["m4a", "caf"].contains($0.pathExtension) }.map { u in
            let v = try? u.resourceValues(forKeys: [.creationDateKey, .fileSizeKey])
            let d = (try? AVAudioPlayer(contentsOf: u).duration) ?? 0
            return Recording(url: u, name: u.deletingPathExtension().lastPathComponent, date: v?.creationDate ?? Date(), duration: d, size: Int64(v?.fileSize ?? 0))
        }.sorted { $0.date > $1.date }
    }

    func newURL() -> URL {
        var name = "ضبط " + Fa.date(Date(), "yyyy-MM-dd HH.mm")
        var u = dir.appendingPathComponent(name + ".m4a"), k = 2
        while FileManager.default.fileExists(atPath: u.path) { name += " (\(k))"; u = dir.appendingPathComponent(name + ".m4a"); k += 1 }
        return u
    }

    func rename(_ r: Recording, to n: String) -> Recording? {
        let clean = n.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return nil }
        let u = dir.appendingPathComponent(clean + "." + r.url.pathExtension)
        guard !FileManager.default.fileExists(atPath: u.path), (try? FileManager.default.moveItem(at: r.url, to: u)) != nil else { return nil }
        reload()
        return items.first { $0.url == u }
    }

    func delete(_ r: Recording) { try? FileManager.default.removeItem(at: r.url); reload() }

    /// برش: فقط بازهٔ [from, to] می‌ماند (فایلِ تازه کنارِ اصلی).
    func trim(_ r: Recording, from: Double, to: Double) async -> Bool {
        let asset = AVURLAsset(url: r.url)
        guard let ex = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else { return false }
        var out = dir.appendingPathComponent(r.name + " (بریده).m4a"), k = 2
        while FileManager.default.fileExists(atPath: out.path) { out = dir.appendingPathComponent(r.name + " (بریده \(k)).m4a"); k += 1 }
        ex.outputURL = out; ex.outputFileType = .m4a
        ex.timeRange = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600), end: CMTime(seconds: to, preferredTimescale: 600))
        await ex.export()
        reload()
        return ex.status == .completed
    }
}

@MainActor
final class Recorder: NSObject, ObservableObject {
    static let shared = Recorder()
    enum State { case idle, recording, paused }
    @Published var state: State = .idle
    @Published var elapsed: Double = 0
    @Published var levels: [Float] = Array(repeating: 0.05, count: 32)
    @Published var error: String?
    @Published var quality = UserDefaults.standard.integer(forKey: "quality") { didSet { UserDefaults.standard.set(quality, forKey: "quality") } }
    private var rec: AVAudioRecorder?
    private var timer: Timer?

    override init() {
        super.init()
        if Demo.on && Demo.mode == "recording" {
            state = .recording; elapsed = 754
            levels = (0..<32).map { i in Float(0.2 + 0.7 * abs(sin(Double(i) * 0.55))) }
        }
    }

    func start() {
        error = nil
        AVAudioSession.sharedInstance().requestRecordPermission { ok in
            Task { @MainActor in
                guard ok else { self.error = "اجازهٔ میکروفون داده نشده؛ از تنظیماتِ آیفون ← ضبط‌یار روشنش کن."; return }
                self.begin()
            }
        }
    }

    private func begin() {
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try s.setActive(true)
            let hi = quality == 1
            let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: hi ? 44100 : 22050,
                                           AVNumberOfChannelsKey: hi ? 2 : 1, AVEncoderBitRateKey: hi ? 128_000 : 48_000,
                                           AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue]
            let r = try AVAudioRecorder(url: Recordings.shared.newURL(), settings: settings)
            r.isMeteringEnabled = true
            guard r.record() else { error = "ضبط شروع نشد."; return }
            rec = r; state = .recording; elapsed = 0
            UIApplication.shared.isIdleTimerDisabled = true
            timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
        } catch { self.error = "ضبط شروع نشد: میکروفون در دسترس نیست." }
    }

    private func tick() {
        guard let r = rec, state == .recording else { return }
        r.updateMeters()
        elapsed = r.currentTime
        let db = r.averagePower(forChannel: 0)
        let v = max(0.05, min(1, (db + 55) / 55))
        levels.removeFirst(); levels.append(v)
    }

    func pause() { rec?.pause(); state = .paused }
    func resume() { rec?.record(); state = .recording }

    func stop() {
        rec?.stop(); rec = nil; timer?.invalidate(); timer = nil
        state = .idle; levels = Array(repeating: 0.05, count: 32)
        UIApplication.shared.isIdleTimerDisabled = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        Recordings.shared.reload()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

struct PlayerView: View {
    @State var r: Recording
    @Environment(\.dismiss) private var dismiss
    @StateObject private var lib = Recordings.shared
    @State private var player: AVAudioPlayer?
    @State private var pos: Double = 0
    @State private var playing = false
    @State private var rate: Float = 1
    @State private var name = ""
    @State private var trimming = false
    @State private var a: Double = 0
    @State private var b: Double = 1
    @State private var msg: String?
    private let t = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TextField("نام", text: $name, onCommit: { if let n = lib.rename(r, to: name) { r = n; reload() } })
                        .font(Fa.font(17, bold: true)).padding(12).background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
                    VStack(spacing: 6) {
                        Slider(value: $pos, in: 0...max(0.1, r.duration), onEditingChanged: { e in if !e { player?.currentTime = pos } })
                        HStack { Text(Fa.duration(Int(pos))); Spacer(); Text(Fa.duration(Int(r.duration))) }
                            .font(Fa.font(12)).foregroundColor(Theme.muted)
                    }.environment(\.layoutDirection, .leftToRight)
                    HStack(spacing: 28) {
                        Button { skip(-10) } label: { Image(systemName: "gobackward.10").font(.system(size: 26)) }
                        Button { toggle() } label: {
                            Image(systemName: playing ? "pause.fill" : "play.fill").font(.system(size: 28, weight: .bold)).foregroundColor(.white)
                                .frame(width: 68, height: 68).background(Circle().fill(Theme.gradient))
                        }
                        Button { skip(10) } label: { Image(systemName: "goforward.10").font(.system(size: 26)) }
                    }.environment(\.layoutDirection, .leftToRight)
                    Picker("", selection: $rate) { Text("۱×").tag(Float(1)); Text("۱٫۲۵×").tag(Float(1.25)); Text("۱٫۵×").tag(Float(1.5)); Text("۲×").tag(Float(2)) }
                        .pickerStyle(.segmented)
                        .onChange(of: rate) { v in player?.rate = v }
                    HStack(spacing: 10) {
                        ActionTile(title: "برش", icon: "scissors") { trimming.toggle(); a = 0; b = r.duration }
                        ShareLink(item: r.url) {
                            VStack(spacing: 6) { Image(systemName: "square.and.arrow.up").font(.system(size: 20, weight: .semibold)); Text("فرستادن").font(Fa.font(12, bold: true)) }
                                .foregroundColor(Theme.primary).frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface2))
                        }
                        ActionTile(title: "حذف", icon: "trash") { player?.stop(); lib.delete(r); dismiss() }
                    }
                    if trimming {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("از " + Fa.duration(Int(a)) + " تا " + Fa.duration(Int(b))).font(Fa.font(13, bold: true))
                            Slider(value: $a, in: 0...max(0.1, r.duration)).environment(\.layoutDirection, .leftToRight)
                            Slider(value: $b, in: 0...max(0.1, r.duration)).environment(\.layoutDirection, .leftToRight)
                            BigButton(title: "ساختِ فایلِ بریده", icon: "scissors") {
                                guard b - a > 0.5 else { msg = "بازه خیلی کوتاه است."; return }
                                Task { msg = await lib.trim(r, from: min(a, b), to: max(a, b)) ? "فایلِ بریده ساخته شد ✓" : "برش انجام نشد."; trimming = false }
                            }
                        }.card(14)
                    }
                    if let m = msg { Text(m).font(Fa.font(13)).foregroundColor(Theme.primary) }
                }.padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("پخش").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
            .onAppear { name = r.name; reload() }
            .onDisappear { player?.stop() }
            .onReceive(t) { _ in if let p = player, playing { pos = p.currentTime; if !p.isPlaying { playing = false } } }
        }
    }

    private func reload() {
        guard !Demo.on else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = try? AVAudioPlayer(contentsOf: r.url)
        player?.enableRate = true; player?.rate = rate; player?.prepareToPlay()
    }
    private func toggle() {
        guard let p = player else { return }
        if p.isPlaying { p.pause(); playing = false } else { try? AVAudioSession.sharedInstance().setActive(true); p.play(); playing = true }
    }
    private func skip(_ s: Double) { guard let p = player else { return }; p.currentTime = max(0, min(p.duration, p.currentTime + s)); pos = p.currentTime }
}
