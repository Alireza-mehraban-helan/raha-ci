import AVFoundation
import SwiftUI
import UIKit

@main
struct ZabtApp: App {
    init() {
        Kit.setup(app: "zabtyar", name: "ضبط‌یار", accent: Theme.primary)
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

struct Home: View {
    @StateObject private var rec = Recorder.shared
    @StateObject private var lib = Recordings.shared
    @State private var settings = false
    @State private var open: Recording?
    @State private var query = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    KitNoticeBar()
                    recorderCard
                    if lib.items.isEmpty {
                        Text("ضبط‌هایت این‌جا می‌آیند.").font(Fa.font(13.5)).foregroundColor(Theme.muted).padding(.vertical, 24)
                    } else {
                        HStack { Text("ضبط‌ها").font(Fa.font(15, bold: true)); Spacer(); Text(Fa.num(lib.items.count) + " فایل").font(Fa.font(12)).foregroundColor(Theme.muted) }
                        ForEach(lib.items.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }) { r in
                            Button { open = r } label: { RecRow(r: r) }.buttonStyle(Press())
                                .contextMenu {
                                    ShareLink(item: r.url) { Label("فرستادن", systemImage: "square.and.arrow.up") }
                                    Button(role: .destructive) { lib.delete(r) } label: { Label("حذف", systemImage: "trash") }
                                }
                        }
                    }
                    AdBanner(placement: "home")
                }.padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("ضبط‌یار")
            .searchable(text: $query, prompt: "جست‌وجو در ضبط‌ها")
            .toolbar { ToolbarItem(placement: .primaryAction) { Button { settings = true } label: { Image(systemName: "gearshape") } } }
            .sheet(item: $open) { r in PlayerView(r: r).rtl().presentationDetents([.medium, .large]) }
            .onAppear { if Demo.openFirst, open == nil { open = lib.items.first } }
            .sheet(isPresented: $settings) {
                NavigationStack {
                    KitSettingsView(shareText: "ضبط‌یار؛ ضبطِ صدای باکیفیت، برش، سرعتِ پخش و فرستادن، رایگان: https://rahadata.ir/apps/zabtyar/") {
                        Section("کیفیتِ ضبط") {
                            Picker("کیفیت", selection: $rec.quality) { Text("معمولی (کم‌حجم)").tag(0); Text("بالا").tag(1) }.pickerStyle(.segmented)
                        }
                    }
                }.rtl()
            }
        }
    }

    private var recorderCard: some View {
        VStack(spacing: 14) {
            Text(Fa.duration(Int(rec.elapsed))).font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundColor(.white).environment(\.layoutDirection, .leftToRight)
            Meter(levels: rec.levels).frame(height: 54)
            HStack(spacing: 22) {
                if rec.state != .idle {
                    Button { rec.state == .paused ? rec.resume() : rec.pause() } label: {
                        Image(systemName: rec.state == .paused ? "play.fill" : "pause.fill").font(.system(size: 22, weight: .bold)).foregroundColor(Theme.gradC)
                            .frame(width: 56, height: 56).background(Circle().fill(.white.opacity(0.9)))
                    }
                }
                Button { rec.state == .idle ? rec.start() : rec.stop() } label: {
                    ZStack {
                        Circle().fill(.white).frame(width: 78, height: 78)
                        if rec.state == .idle { Circle().fill(Color(hex: 0xE11D48)).frame(width: 60, height: 60) }
                        else { RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0xE11D48)).frame(width: 30, height: 30) }
                    }
                }
            }
            Text(rec.state == .idle ? "برای ضبط بزن" : rec.state == .paused ? "متوقف" : "در حالِ ضبط… (با قفلِ گوشی هم ادامه می‌دهد)")
                .font(Fa.font(12.5)).foregroundColor(.white.opacity(0.9))
            if let e = rec.error { Text(e).font(Fa.font(12.5, bold: true)).foregroundColor(.white) }
        }
        .frame(maxWidth: .infinity).padding(22)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.gradient))
    }
}

struct Meter: View {
    let levels: [Float]
    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, l in
                Capsule().fill(.white.opacity(0.9)).frame(width: 4, height: max(4, CGFloat(l) * 54))
            }
        }.animation(.linear(duration: 0.08), value: levels)
    }
}

struct RecRow: View {
    let r: Recording
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform").font(.system(size: 20, weight: .semibold)).foregroundColor(.white)
                .frame(width: 46, height: 46).background(RoundedRectangle(cornerRadius: 14).fill(Theme.gradient))
            VStack(alignment: .leading, spacing: 3) {
                Text(r.name).font(Fa.font(14.5, bold: true)).foregroundColor(Theme.text).lineLimit(1)
                Text(Fa.date(r.date, "d MMMM، HH:mm") + " · " + Fa.duration(Int(r.duration)) + " · " + Fa.bytes(r.size)).font(Fa.font(12)).foregroundColor(Theme.muted)
            }
            Spacer()
            Image(systemName: "play.circle.fill").font(.system(size: 26)).foregroundColor(Theme.primary)
        }.card(12)
    }
}
