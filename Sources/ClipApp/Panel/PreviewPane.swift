import AppKit
import ClipCore
import SwiftUI

struct PreviewPane: View {
    let detail: ClipDetail?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let detail {
                ThemeDivider()
                InfoRows(detail: detail)
            }
        }
        .background(alignment: .topLeading) {
            if theme.decorations.contains(.rain) {
                Image(nsImage: RainImage.image)
                    .allowsHitTesting(false)
            }
        }
        .clipped()
    }

    @ViewBuilder
    private var content: some View {
        if let detail {
            switch detail.summary.kind {
            case .text, .link:
                ScrollView {
                    Text(textWithRemainder(detail))
                        .font(theme.fonts.preview.font())
                        .foregroundStyle(theme.previewText.color)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(16)
                }
            case .image:
                VStack(spacing: 0) {
                    if let url = detail.imageFileURL {
                        ImagePreview(url: url)
                            .padding(16)
                    }
                    if let recognized = detail.recognizedText {
                        ThemeDivider()
                        RecognizedText(text: recognized)
                    }
                }
            case .file:
                FileList(urls: detail.fileURLs)
            }
        } else {
            Color.clear
        }
    }

    private func textWithRemainder(_ detail: ClipDetail) -> String {
        let text = detail.text ?? ""
        switch detail.remainingCharacters {
        case 0: return text
        case 1: return text + "\n\n" + String(localized: "… 1 more character")
        default:
            let count = detail.remainingCharacters.formatted()
            return text + "\n\n" + String(localized: "… \(count) more characters")
        }
    }
}

/// The text read from an image, under the picture.
private struct RecognizedText: View {
    let text: String
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(localized: "Text in Image"))
                .font(theme.fonts.heading.font())
                .foregroundStyle(theme.section.color)
            ScrollView {
                Text(text)
                    .font(theme.fonts.preview.font())
                    .foregroundStyle(theme.previewText.color)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxHeight: 120)
    }
}

private struct ImagePreview: View {
    let url: URL
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: NSScreen.main?.backingScaleFactor ?? 2)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: url) {
            image = await PreviewImageLoader.load(url)
        }
    }
}

private struct FileList: View {
    let urls: [URL]
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(urls, id: \.self) { url in
                    HStack(spacing: 10) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .frame(width: 32, height: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(url.lastPathComponent)
                                .font(theme.fonts.ui.font(size: 13, weight: .medium))
                                .foregroundStyle(theme.text.color)
                                .lineLimit(1)
                            Text(url.deletingLastPathComponent().path)
                                .font(theme.fonts.ui.font(size: 11))
                                .foregroundStyle(theme.secondary.color)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(16)
        }
    }
}

private struct InfoRows: View {
    let detail: ClipDetail
    @Environment(\.theme) private var theme

    var body: some View {
        let item = detail.summary
        VStack(spacing: 0) {
            row(String(localized: "Source")) {
                HStack(spacing: 6) {
                    if let icon = item.sourceIcon {
                        Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                    }
                    Text(item.sourceTitle)
                }
            }
            row(String(localized: "Type")) { Text(item.kind.title) }
            switch item.kind {
            case .text, .link:
                row(String(localized: "Characters")) { Text((item.metadata.characterCount ?? 0).formatted()) }
                row(String(localized: "Words")) { Text((item.metadata.wordCount ?? 0).formatted()) }
                if let text = detail.text, let date = TextTransform.unixTimeToDate.apply(to: text) {
                    row(String(localized: "Date")) { Text(date) }
                }
            case .image:
                row(String(localized: "Dimensions")) {
                    Text("\(item.metadata.imageWidth ?? 0)×\(item.metadata.imageHeight ?? 0)")
                }
                row(String(localized: "Size")) { Text(byteCount(item.metadata.byteCount)) }
            case .file:
                row(String(localized: "File count")) { Text((item.metadata.fileCount ?? 0).formatted()) }
                row(String(localized: "Path")) {
                    Text(detail.fileURLs.first?.deletingLastPathComponent().path ?? "")
                        .truncationMode(.middle)
                }
            }
            row(String(localized: "Times copied")) { Text(item.copyCount.formatted()) }
            row(String(localized: "Last copied")) { Text(item.lastCopiedAt.formatted(date: .abbreviated, time: .shortened)) }
            row(String(localized: "First copied")) { Text(item.firstCopiedAt.formatted(date: .abbreviated, time: .shortened)) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func row<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(theme.secondary.color)
            Spacer(minLength: 12)
            value()
                .foregroundStyle(theme.text.color)
                .lineLimit(1)
        }
        .font(theme.fonts.ui.font(size: 12))
        .frame(height: 24)
    }

    private func byteCount(_ bytes: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
