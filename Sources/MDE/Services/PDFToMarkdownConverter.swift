import AppKit
import Foundation
import PDFKit
import Vision

public enum PDFToMarkdownConverter {
    private struct ExtractedLine {
        let pageIndex: Int
        let text: String
        let bounds: CGRect
        let fontSize: CGFloat
        let isBold: Bool
        let isMonospace: Bool
    }

    /// Converts a PDFDocument into clean, structured Markdown asynchronously (with Vision OCR fallback for scanned pages).
    public static func convert(
        pdfURL: URL?,
        document: PDFDocument,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async -> String {
        let totalPages = document.pageCount
        guard totalPages > 0 else { return "" }

        // Load a fresh PDFDocument off main actor if URL is available so UI stays 100% responsive
        return await Task.detached(priority: .userInitiated) {
            let workDoc = pdfURL.flatMap { PDFDocument(url: $0) } ?? document
            var allPageLines: [[ExtractedLine]] = []
            var pageSizes: [CGSize] = []

            for pageIdx in 0..<workDoc.pageCount {
                guard let page = workDoc.page(at: pageIdx) else {
                    allPageLines.append([])
                    pageSizes.append(.zero)
                    continue
                }
                let mediaBox = page.bounds(for: .mediaBox)
                pageSizes.append(mediaBox.size)

                var lines = extractTextLines(from: page, pageIndex: pageIdx)
                let totalChars = lines.reduce(0) { $0 + $1.text.count }

                // Fallback to macOS native Vision OCR for scanned / image-only PDF pages
                if totalChars < 12 {
                    let ocrLines = recognizeLinesWithVisionOCR(from: page, pageIndex: pageIdx, pageSize: mediaBox.size)
                    if !ocrLines.isEmpty {
                        lines = ocrLines
                    }
                }

                allPageLines.append(lines)
                progress?(Double(pageIdx + 1) / Double(max(1, workDoc.pageCount)))
            }

            return buildMarkdown(from: allPageLines, pageSizes: pageSizes)
        }.value
    }

    // MARK: - Line Extraction via PDFKit

    private static func extractTextLines(from page: PDFPage, pageIndex: Int) -> [ExtractedLine] {
        guard let pageString = page.string, !pageString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        let fullSelection = page.selection(for: page.bounds(for: .mediaBox))
        let lineSelections = fullSelection?.selectionsByLine() ?? []

        var extracted: [ExtractedLine] = []
        if !lineSelections.isEmpty {
            for sel in lineSelections {
                let rawText = (sel.string ?? "")
                    .replacingOccurrences(of: "\u{00A0}", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawText.isEmpty else { continue }

                let bounds = sel.bounds(for: page)
                let style = inspectStyle(of: sel.attributedString)
                extracted.append(
                    ExtractedLine(
                        pageIndex: pageIndex,
                        text: rawText,
                        bounds: bounds,
                        fontSize: style.fontSize,
                        isBold: style.isBold,
                        isMonospace: style.isMonospace
                    )
                )
            }
        } else {
            // Fallback: split raw page string by newline
            let fallbackLines = pageString.components(separatedBy: .newlines)
            let mediaH = page.bounds(for: .mediaBox).height
            for (idx, raw) in fallbackLines.enumerated() {
                let trimmed = raw.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { continue }
                let y = max(0, mediaH - CGFloat(idx + 1) * 18)
                extracted.append(
                    ExtractedLine(
                        pageIndex: pageIndex,
                        text: trimmed,
                        bounds: CGRect(x: 40, y: y, width: 500, height: 14),
                        fontSize: 12,
                        isBold: false,
                        isMonospace: false
                    )
                )
            }
        }

        // Sort top-to-bottom (higher Y first in PDF coordinate space), then left-to-right
        extracted.sort { a, b in
            if abs(a.bounds.midY - b.bounds.midY) > max(4, min(a.bounds.height, b.bounds.height) * 0.45) {
                return a.bounds.midY > b.bounds.midY
            }
            return a.bounds.minX < b.bounds.minX
        }
        return extracted
    }

    private static func inspectStyle(of attributed: NSAttributedString?) -> (fontSize: CGFloat, isBold: Bool, isMonospace: Bool) {
        guard let attr = attributed, attr.length > 0 else {
            return (12.0, false, false)
        }
        var sizeWeights: [CGFloat: Int] = [:]
        var boldChars = 0
        var monoChars = 0
        var totalChars = 0

        attr.enumerateAttribute(.font, in: NSRange(location: 0, length: attr.length), options: []) { value, range, _ in
            guard let font = value as? NSFont else { return }
            let weight = range.length
            totalChars += weight
            let rounded = (font.pointSize * 2).rounded() / 2
            sizeWeights[rounded, default: 0] += weight

            let traits = font.fontDescriptor.symbolicTraits
            let nameLower = font.fontName.lowercased()
            if traits.contains(.bold) || nameLower.contains("bold") || nameLower.contains("semibold") || nameLower.contains("heavy") || nameLower.contains("black") {
                boldChars += weight
            }
            if traits.contains(.monoSpace) || nameLower.contains("mono") || nameLower.contains("courier") || nameLower.contains("menlo") || nameLower.contains("consolas") {
                monoChars += weight
            }
        }

        let dominantSize = sizeWeights.max(by: { $0.value < $1.value })?.key ?? 12.0
        let isBold = totalChars > 0 && Double(boldChars) / Double(totalChars) >= 0.55
        let isMono = totalChars > 0 && Double(monoChars) / Double(totalChars) >= 0.65
        return (dominantSize, isBold, isMono)
    }

    // MARK: - Native macOS Vision OCR Fallback for Scanned Pages

    private static func recognizeLinesWithVisionOCR(
        from page: PDFPage,
        pageIndex: Int,
        pageSize: CGSize
    ) -> [ExtractedLine] {
        guard pageSize.width > 0, pageSize.height > 0 else { return [] }
        let scale: CGFloat = 2.0
        let thumbSize = NSSize(width: pageSize.width * scale, height: pageSize.height * scale)
        let image = page.thumbnail(of: thumbSize, for: .mediaBox)
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return []
        }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }

        guard let observations = request.results, !observations.isEmpty else {
            return []
        }

        var lines: [ExtractedLine] = []
        for obs in observations {
            guard let candidate = obs.topCandidates(1).first else { continue }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            let box = obs.boundingBox
            let rect = CGRect(
                x: box.minX * pageSize.width,
                y: box.minY * pageSize.height,
                width: box.width * pageSize.width,
                height: box.height * pageSize.height
            )
            let estFontSize = max(9, min(32, rect.height * 0.78))
            lines.append(
                ExtractedLine(
                    pageIndex: pageIndex,
                    text: text,
                    bounds: rect,
                    fontSize: estFontSize,
                    isBold: false,
                    isMonospace: false
                )
            )
        }

        lines.sort { a, b in
            if abs(a.bounds.midY - b.bounds.midY) > max(4, min(a.bounds.height, b.bounds.height) * 0.45) {
                return a.bounds.midY > b.bounds.midY
            }
            return a.bounds.minX < b.bounds.minX
        }
        return lines
    }

    // MARK: - Markdown Structure Reconstruction

    private static func buildMarkdown(from pageLines: [[ExtractedLine]], pageSizes: [CGSize]) -> String {
        let allLines = pageLines.flatMap { $0 }
        guard !allLines.isEmpty else { return "" }

        // 1. Estimate body font size (weighted mode by character count)
        var fontHistogram: [CGFloat: Int] = [:]
        for line in allLines {
            let bucket = line.fontSize.rounded()
            fontHistogram[bucket, default: 0] += line.text.count
        }
        let bodyFontSize = fontHistogram.max(by: { $0.value < $1.value })?.key ?? 12.0

        // 2. Detect repeating running headers / footers across 3+ pages
        var edgeFrequency: [String: Int] = [:]
        if pageLines.count >= 3 {
            for (idx, lines) in pageLines.enumerated() {
                let pageH = pageSizes[idx].height
                guard pageH > 0 else { continue }
                for line in lines {
                    let isTopOrBottom = line.bounds.maxY > pageH * 0.92 || line.bounds.minY < pageH * 0.08
                    if isTopOrBottom {
                        let key = line.text.trimmingCharacters(in: .whitespaces)
                        edgeFrequency[key, default: 0] += 1
                    }
                }
            }
        }
        let repeatedEdgeTexts = Set(edgeFrequency.filter { $0.value >= 3 }.keys)

        // 3. Convert each page into visual rows (grouping same-Y fragments for tables/columns)
        var blocks: [String] = []
        var pendingParagraph = ""
        var pendingCodeLines: [String] = []
        var pendingTableRows: [[String]] = []

        func flushParagraph() {
            let trimmed = pendingParagraph.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                blocks.append(trimmed)
            }
            pendingParagraph = ""
        }

        func flushCodeBlock() {
            if !pendingCodeLines.isEmpty {
                blocks.append("```\n" + pendingCodeLines.joined(separator: "\n") + "\n```")
                pendingCodeLines.removeAll()
            }
        }

        func flushTable() {
            guard !pendingTableRows.isEmpty else { return }
            if pendingTableRows.count == 1 {
                // Single multi-column line is more likely plain text than a 1-row table
                blocks.append(pendingTableRows[0].joined(separator: "  "))
                pendingTableRows.removeAll()
                return
            }
            let colCount = pendingTableRows.map(\.count).max() ?? 1
            let header = padRow(pendingTableRows[0], to: colCount)
            let divider = Array(repeating: ":---", count: colCount)
            var mdRows = [
                "| " + header.map(escapeTableCell).joined(separator: " | ") + " |",
                "| " + divider.joined(separator: " | ") + " |"
            ]
            for row in pendingTableRows.dropFirst() {
                let padded = padRow(row, to: colCount)
                mdRows.append("| " + padded.map(escapeTableCell).joined(separator: " | ") + " |")
            }
            blocks.append(mdRows.joined(separator: "\n"))
            pendingTableRows.removeAll()
        }

        for (pageIdx, rawLines) in pageLines.enumerated() {
            let pageSize = pageSizes[pageIdx]
            let filtered = rawLines.filter { line in
                if repeatedEdgeTexts.contains(line.text) { return false }
                if isStandalonePageNumber(line.text, bounds: line.bounds, pageHeight: pageSize.height) {
                    return false
                }
                return true
            }

            let rows = groupIntoVisualRows(filtered, bodyFontSize: bodyFontSize)
            var prevRowBottomY: CGFloat?
            var prevRowRightX: CGFloat = 0
            let pageRightMargin = (filtered.map { $0.bounds.maxX }.max() ?? (pageSize.width * 0.85))

            for row in rows {
                let rowTopY = row.map { $0.bounds.maxY }.max() ?? 0
                let rowBottomY = row.map { $0.bounds.minY }.min() ?? 0
                let rowHeight = max(bodyFontSize, rowTopY - rowBottomY)
                let verticalGap = prevRowBottomY.map { $0 - rowTopY } ?? 0

                // Check if row is a multi-column table row
                if row.count >= 2 && hasClearColumnGaps(row, bodyFontSize: bodyFontSize) {
                    flushParagraph()
                    flushCodeBlock()
                    pendingTableRows.append(row.map(\.text))
                    prevRowBottomY = rowBottomY
                    prevRowRightX = row.last?.bounds.maxX ?? 0
                    continue
                } else {
                    flushTable()
                }

                let mergedRowText = joinHorizontalSegments(row)
                let dominantSize = row.map(\.fontSize).max() ?? bodyFontSize
                let isBold = row.allSatisfy(\.isBold)
                let isMono = row.allSatisfy(\.isMonospace)

                // Monospace code block
                if isMono && mergedRowText.count < 160 {
                    flushParagraph()
                    pendingCodeLines.append(mergedRowText)
                    prevRowBottomY = rowBottomY
                    prevRowRightX = row.last?.bounds.maxX ?? 0
                    continue
                } else {
                    flushCodeBlock()
                }

                // Heading detection
                if let headingLevel = detectHeadingLevel(
                    text: mergedRowText,
                    fontSize: dominantSize,
                    bodyFontSize: bodyFontSize,
                    isBold: isBold
                ) {
                    flushParagraph()
                    let hashes = String(repeating: "#", count: headingLevel)
                    blocks.append("\(hashes) \(mergedRowText)")
                    prevRowBottomY = rowBottomY
                    prevRowRightX = row.last?.bounds.maxX ?? 0
                    continue
                }

                // Bullet / Numbered List item
                if let normalizedListItem = normalizeListLine(mergedRowText) {
                    flushParagraph()
                    blocks.append(normalizedListItem)
                    prevRowBottomY = rowBottomY
                    prevRowRightX = row.last?.bounds.maxX ?? 0
                    continue
                }

                // Body paragraph merging: join soft-wrapped lines inside the same paragraph cleanly
                let startsNewParagraph =
                    pendingParagraph.isEmpty ||
                    verticalGap > rowHeight * 0.95 ||
                    endsWithStrongSentencePunctuation(pendingParagraph) && prevRowRightX < pageRightMargin * 0.86

                if startsNewParagraph {
                    flushParagraph()
                    pendingParagraph = mergedRowText
                } else {
                    pendingParagraph = smartJoinLines(pendingParagraph, mergedRowText)
                }

                prevRowBottomY = rowBottomY
                prevRowRightX = row.last?.bounds.maxX ?? 0
            }

            // Flush at page boundary unless the paragraph clearly continues mid-sentence across pages
            flushCodeBlock()
            flushTable()
            if !pendingParagraph.isEmpty && endsWithStrongSentencePunctuation(pendingParagraph) {
                flushParagraph()
            }
        }

        flushParagraph()
        flushCodeBlock()
        flushTable()

        return blocks.joined(separator: "\n\n")
    }

    // MARK: - Formatting & Heuristics Helpers (Internal for Tests)

    private static func groupIntoVisualRows(_ lines: [ExtractedLine], bodyFontSize: CGFloat) -> [[ExtractedLine]] {
        var rows: [[ExtractedLine]] = []
        let yTolerance = max(4.0, bodyFontSize * 0.48)
        for line in lines {
            if var lastRow = rows.last,
               let firstInRow = lastRow.first,
               abs(firstInRow.bounds.midY - line.bounds.midY) <= yTolerance {
                lastRow.append(line)
                lastRow.sort { $0.bounds.minX < $1.bounds.minX }
                rows[rows.count - 1] = lastRow
            } else {
                rows.append([line])
            }
        }
        return rows
    }

    private static func hasClearColumnGaps(_ row: [ExtractedLine], bodyFontSize: CGFloat) -> Bool {
        guard row.count >= 2 else { return false }
        let minGap = max(14.0, bodyFontSize * 1.45)
        for idx in 0..<(row.count - 1) {
            let gap = row[idx + 1].bounds.minX - row[idx].bounds.maxX
            if gap >= minGap {
                return true
            }
        }
        return false
    }

    private static func joinHorizontalSegments(_ row: [ExtractedLine]) -> String {
        guard !row.isEmpty else { return "" }
        var result = row[0].text
        for seg in row.dropFirst() {
            result = smartJoinLines(result, seg.text)
        }
        return result
    }

    public static func smartJoinLines(_ first: String, _ second: String) -> String {
        guard !first.isEmpty else { return second }
        guard !second.isEmpty else { return first }

        // De-hyphenate English word splits across lines (e.g. "implemen-" + "tation")
        if first.hasSuffix("-"),
           let prevChar = first.dropLast().last, prevChar.isASCII && prevChar.isLetter,
           let nextFirst = second.first, nextFirst.isASCII && nextFirst.isLetter {
            return String(first.dropLast()) + second
        }

        let lastScalar = first.unicodeScalars.last
        let nextScalar = second.unicodeScalars.first
        if isCJK(lastScalar) || isCJK(nextScalar) {
            return first + second
        }
        return first + " " + second
    }

    private static func isCJK(_ scalar: UnicodeScalar?) -> Bool {
        guard let v = scalar?.value else { return false }
        return (0x4E00...0x9FFF).contains(v)
            || (0x3400...0x4DBF).contains(v)
            || (0x3000...0x303F).contains(v)
            || (0xFF00...0xFFEF).contains(v)
    }

    private static func detectHeadingLevel(
        text: String,
        fontSize: CGFloat,
        bodyFontSize: CGFloat,
        isBold: Bool
    ) -> Int? {
        let len = text.count
        guard len >= 1 && len <= 72 else { return nil }
        // Full sentences ending with Chinese/English period are rarely headings
        if text.hasSuffix("。") || text.hasSuffix("；") || text.hasSuffix(";") {
            return nil
        }

        let ratio = fontSize / max(6.0, bodyFontSize)
        if ratio >= 1.50 { return 1 }
        if ratio >= 1.24 { return 2 }
        if ratio >= 1.09 && (isBold || len <= 36) { return 3 }

        if isBold && len <= 42 {
            // Chinese/numeric section headings like "一、引言"、"1.1 背景"、"第 2 章"
            if text.range(of: #"^([一二三四五六七八九十]+[、.．]|第[一二三四五六七八九十0-9]+[章节部分]|\d+(\.\d+){0,2}\s+)"#, options: .regularExpression) != nil {
                return ratio >= 1.05 ? 2 : 3
            }
        }
        return nil
    }

    private static func normalizeListLine(_ text: String) -> String? {
        let bulletPrefixes = ["• ", "● ", "▪ ", "◦ ", "· ", "– ", "— ", "- ", "* "]
        for prefix in bulletPrefixes {
            if text.hasPrefix(prefix) {
                return "- " + text.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            }
        }
        if let first = text.first, ["•", "●", "▪", "◦"].contains(first), text.count > 1 {
            return "- " + text.dropFirst().trimmingCharacters(in: .whitespaces)
        }
        if text.range(of: #"^\d+[\.、\)]\s+\S"#, options: .regularExpression) != nil {
            let normalized = text.replacingOccurrences(
                of: #"^(\d+)[\.、\)]\s+"#,
                with: "$1. ",
                options: .regularExpression
            )
            return normalized
        }
        return nil
    }

    private static func endsWithStrongSentencePunctuation(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let last = trimmed.last else { return false }
        return ["。", "！", "？", ".", "!", "?", "：", ":"].contains(last)
    }

    private static func isStandalonePageNumber(_ text: String, bounds: CGRect, pageHeight: CGFloat) -> Bool {
        guard pageHeight > 0 else { return false }
        let nearEdge = bounds.minY < pageHeight * 0.10 || bounds.maxY > pageHeight * 0.92
        guard nearEdge else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return trimmed.range(of: #"^(-?\s*\d+\s*-?|Page\s+\d+(\s+of\s+\d+)?|\d+\s*/\s*\d+|第\s*\d+\s*页.*)$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func padRow(_ row: [String], to count: Int) -> [String] {
        if row.count >= count { return Array(row.prefix(count)) }
        return row + Array(repeating: "", count: count - row.count)
    }

    private static func escapeTableCell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }
}
