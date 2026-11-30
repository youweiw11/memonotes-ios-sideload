import SwiftUI
import PhotosUI

struct ImageProcessView: View {
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var originalImages: [UIImage] = []
    @State private var processedItems: [ProcessedItem] = []
    @State private var removeShadow = true
    @State private var blackWhite = true
    @State private var processing = false
    @State private var progressText = ""
    @State private var savedCount = 0
    @State private var showSavedAlert = false
    @State private var loading = false
    @State private var loadFailedCount = 0
    @State private var showLoadAlert = false
    @State private var viewerImages: [UIImage]?
    @State private var viewerIndex = 0

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("本地处理")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("去阴影、转黑白，生成适合打印的图片")
                        .font(.title3.weight(.semibold))
                    Text("处理全部在本机完成，图片不会上传。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            Section("选择图片") {
                PhotosPicker(selection: $pickerItems, maxSelectionCount: 9, matching: .images) {
                    Label("选择图片（最多 9 张）", systemImage: "photo.on.rectangle")
                }
                .disabled(processing || loading)

                if loading {
                    HStack {
                        ProgressView()
                        Text("正在读取图片…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if !originalImages.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(originalImages.enumerated()), id: \.offset) { _, image in
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }
            }

            Section("处理选项") {
                Toggle("去除阴影", isOn: $removeShadow)
                Toggle("黑白二值化", isOn: $blackWhite)
            }

            Section {
                Button {
                    processAll()
                } label: {
                    Label(processing ? "处理中…" : "开始处理", systemImage: processing ? "hourglass" : "wand.and.stars")
                }
                .disabled(processing || originalImages.isEmpty)

                if processing {
                    ProgressView(value: Double(processedItems.count), total: Double(max(originalImages.count, 1)))
                    Text(progressText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !processedItems.isEmpty {
                Section("处理结果") {
                    ForEach(processedItems) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                if let original = item.original {
                                    Button {
                                        openOriginalViewer(for: item)
                                    } label: {
                                        Image(uiImage: original)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 90, height: 90)
                                            .background(Color.gray.opacity(0.1))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                }
                                Image(systemName: "arrow.right")
                                    .foregroundStyle(.secondary)
                                if let processed = item.image {
                                    Button {
                                        openViewer(for: item)
                                    } label: {
                                        Image(uiImage: processed)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 90, height: 90)
                                            .background(Color.gray.opacity(0.1))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.gray.opacity(0.12))
                                        .frame(width: 90, height: 90)
                                        .overlay(Text("失败").font(.caption).foregroundStyle(.secondary))
                                }
                            }
                            Text(item.info)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }

                    Text("点按原图或结果图可放大查看，左右滑动切换")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        saveAll()
                    } label: {
                        Label("保存全部到相册", systemImage: "square.and.arrow.down")
                    }
                    .disabled(processedItems.allSatisfy { $0.image == nil })
                }
            }
        }
        .navigationTitle("图片处理")
        .fullScreenCover(
            isPresented: Binding(
                get: { viewerImages != nil },
                set: { if !$0 { viewerImages = nil } }
            )
        ) {
            if let images = viewerImages {
                PhotoViewer(images: images, initialIndex: viewerIndex)
            }
        }
        .alert("保存完成", isPresented: $showSavedAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text("已保存 \(savedCount) 张图片到相册。")
        }
        .alert("有图片读取失败", isPresented: $showLoadAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text("\(loadFailedCount) 张图片无法读取。请确认照片已下载到本机、格式为常见图片（JPEG/PNG/HEIC）后重试。若仍失败，可先在系统相册「共享」→「存储到文件」再重新选择。")
        }
        .onChange(of: pickerItems) { items in
            // 关键：清空 pickerItems 会再次触发本回调，若不过滤空数组会把已加载图片覆盖为空。
            guard !items.isEmpty else { return }
            loading = true
            Task {
                var loaded: [UIImage] = []
                var failed = 0
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        loaded.append(image)
                    } else {
                        failed += 1
                    }
                }
                await MainActor.run {
                    originalImages = loaded
                    processedItems = []
                    progressText = ""
                    loadFailedCount = failed
                    showLoadAlert = failed > 0
                    loading = false
                    pickerItems = []
                }
            }
        }
    }

    private func processAll() {
        let sources = originalImages
        let shouldRemoveShadow = removeShadow
        let shouldBlackWhite = blackWhite
        processing = true
        processedItems = []
        progressText = "准备处理 \(sources.count) 张图片"

        DispatchQueue.global(qos: .userInitiated).async {
            var results: [ProcessedItem] = []
            for (index, source) in sources.enumerated() {
                let resized = ImageAlgorithm.resize(source)
                var item: ProcessedItem
                if var rgba = ImageAlgorithm.rgba(from: resized) {
                    let threshold = ImageAlgorithm.process(
                        data: &rgba.data,
                        width: rgba.width,
                        height: rgba.height,
                        removeShadow: shouldRemoveShadow,
                        blackWhite: shouldBlackWhite
                    )
                    let output = ImageAlgorithm.image(from: rgba.data, width: rgba.width, height: rgba.height)
                    let info = "\(rgba.width)×\(rgba.height)\(shouldBlackWhite ? " · 黑白阈值 \(threshold)" : "")"
                    item = ProcessedItem(original: resized, image: output, info: info)
                } else {
                    item = ProcessedItem(original: resized, image: nil, info: "读取图片失败")
                }
                results.append(item)

                DispatchQueue.main.async {
                    progressText = "已处理 \(index + 1)/\(sources.count)"
                }
            }
            DispatchQueue.main.async {
                processedItems = results
                processing = false
            }
        }
    }

    private func openViewer(for item: ProcessedItem) {
        let validItems = processedItems.filter { $0.image != nil }
        let images = validItems.compactMap { $0.image }
        guard !images.isEmpty else { return }
        viewerImages = images
        viewerIndex = validItems.firstIndex { $0.id == item.id } ?? 0
    }

    private func openOriginalViewer(for item: ProcessedItem) {
        let validItems = processedItems.filter { $0.original != nil }
        let images = validItems.compactMap { $0.original }
        guard !images.isEmpty else { return }
        viewerImages = images
        viewerIndex = validItems.firstIndex { $0.id == item.id } ?? 0
    }

    private func saveAll() {
        var count = 0
        for item in processedItems {
            guard let image = item.image else { continue }
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            count += 1
        }
        savedCount = count
        showSavedAlert = true
    }
}

private struct ProcessedItem: Identifiable {
    let id = UUID()
    let original: UIImage?
    let image: UIImage?
    let info: String
}
