import SwiftUI

struct ReportBrowserView: View {
    @EnvironmentObject var albums: AlbumManager

    private var albumsWithReports: [ExamAlbum] {
        albums.albums.filter { !albums.reports(in: $0.id).isEmpty }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                if albumsWithReports.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "doc.text.magnifyingglass").font(.system(size: 60)).foregroundColor(Theme.text2)
                        Text("暂无报告").font(.title2.bold()).foregroundColor(Theme.text)
                        Text("医生端撰写并生成报告后，会显示在这里")
                            .font(.subheadline).foregroundColor(Theme.text2)
                    }
                } else {
                    List {
                        ForEach(albumsWithReports) { album in
                            ForEach(albums.reports(in: album.id)) { report in
                                NavigationLink(value: report.id) {
                                    HStack(spacing: 14) {
                                        Image(systemName: "doc.text.fill").font(.title2).foregroundColor(Theme.success)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(album.name).font(.subheadline.bold()).foregroundColor(Theme.text)
                                            Text("\(report.entries.count) 项检查 · \(report.createdAt.formatted())")
                                                .font(.caption).foregroundColor(Theme.text2)
                                        }
                                    }
                                }
                                .listRowBackground(Theme.surface)
                            }
                        }
                    }
                    .listStyle(.plain).scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("报告端")
            .navigationDestination(for: String.self) { rid in
                if let report = albums.reports.values.first(where: { $0.id == rid }) {
                    ReportDetailView(report: report)
                }
            }
        }
    }
}

struct ReportDetailView: View {
    @EnvironmentObject var albums: AlbumManager
    let report: ExamReport
    @State private var showLong = false
    @State private var longImage: UIImage?
    @State private var shortImages: [(id: String, image: UIImage)] = []

    private func loadImage(_ assetID: String) -> UIImage? {
        guard let key = try? CryptoManager.shared.albumKey(for: report.albumID, create: false),
              let a = albums.asset(id: assetID, albumID: report.albumID),
              let data = try? CryptoManager.shared.open(
                Data(contentsOf: StorageManager.shared.mediaURL(for: a.encryptedFileName)), using: key
              ) else { return nil }
        return UIImage(data: data)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("体检报告").font(.title2.bold()).foregroundColor(Theme.text)
                    Text("生成时间：\(report.createdAt.formatted()) · 医师：\(report.author)")
                        .font(.caption).foregroundColor(Theme.text2)

                    if !report.summary.isEmpty {
                        Text(report.summary).font(.subheadline).foregroundColor(Theme.text2)
                            .padding(14).cardBackground()
                    }

                    ForEach(report.entries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(entry.itemName).font(.headline).foregroundColor(Theme.accent)
                            Text("检查情况：\(entry.findings)").font(.footnote).foregroundColor(Theme.text2)
                            Text("处理建议：\(entry.recommendation)").font(.footnote).foregroundColor(Theme.text2)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).cardBackground()
                    }

                    if !shortImages.isEmpty {
                        Text("报告短图").font(.headline).foregroundColor(Theme.text)
                        ForEach(shortImages, id: \.id) { pair in
                            Image(uiImage: pair.image).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    if let longID = report.longImageID {
                        Button {
                            if longImage == nil { longImage = loadImage(longID) }
                            showLong = true
                        } label: { Label("预览报告长图", systemImage: "photo").primaryButton() }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("报告详情")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showLong) {
            if let longImage {
                NavigationStack {
                    ZoomableImageView(image: longImage)
                        .ignoresSafeArea()
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("导出") { exportImage(longImage) }
                            }
                        }
                }
            }
        }
        .onAppear {
            for id in report.shortImageIDs {
                if let img = loadImage(id) { shortImages.append((id, img)) }
            }
        }
    }

    private func exportImage(_ image: UIImage) {
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let window = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let root = window.windows.first?.rootViewController {
            root.present(vc, animated: true)
        }
    }
}
