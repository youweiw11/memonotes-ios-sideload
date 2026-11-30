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
                .disabled(processing)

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
                                    Image(uiImage: original)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 90, height: 90)
                                        .background(Color.gray.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                Image(systemName: "arrow.right")
                                    .foregroundStyle(.secondary)
                                if let processed = item.image {
                                    Image(uiImage: processed)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 90, height: 90)
                                        .background(Color.gray.opacity(0.1))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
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
        .alert("保存完成", isPresented: $showSavedAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text("已保存 \(savedCount) 张图片到相册。")
        }
        .onChange(of: pickerItems) { items in
            Task {
                var loaded: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        loaded.append(image)
                    }
                }
                await MainActor.run {
                    originalImages = loaded
                    processedItems = []
                    progressText = ""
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
