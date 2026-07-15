import CoreGraphics
import Foundation

public struct TextFormatter: Sendable {
    public init() {}

    public func format(_ blocks: [RecognizedBlock], mode: CleanupMode) -> String {
        let lines = makeLines(from: blocks)
        guard !lines.isEmpty else { return "" }

        let output: String
        switch mode {
        case .smart:
            output = smartText(from: lines)
        case .preserveLayout:
            output = layoutText(from: lines)
        }

        return output
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
    }

    private struct Line {
        var text: String
        var bounds: CGRect
    }

    private func makeLines(from blocks: [RecognizedBlock]) -> [Line] {
        let usable = blocks
            .map {
                RecognizedBlock(
                    text: normalizedInlineWhitespace($0.text),
                    boundingBox: $0.boundingBox.standardized,
                    confidence: $0.confidence
                )
            }
            .filter { !$0.text.isEmpty && $0.boundingBox.width > 0 && $0.boundingBox.height > 0 }

        guard !usable.isEmpty else { return [] }
        let medianHeight = median(usable.map(\.boundingBox.height))
        let ordered = usable.sorted {
            let verticalDifference = abs($0.boundingBox.midY - $1.boundingBox.midY)
            if verticalDifference <= max(medianHeight * 0.35, 0.002) {
                return $0.boundingBox.minX < $1.boundingBox.minX
            }
            return $0.boundingBox.midY > $1.boundingBox.midY
        }

        var rows: [[RecognizedBlock]] = []
        var rowBounds: [CGRect] = []

        for block in ordered {
            if let index = bestRowIndex(for: block.boundingBox, rowBounds: rowBounds, medianHeight: medianHeight) {
                rows[index].append(block)
                rowBounds[index] = rowBounds[index].union(block.boundingBox)
            } else {
                rows.append([block])
                rowBounds.append(block.boundingBox)
            }
        }

        return zip(rows, rowBounds)
            .map { row, bounds in
                let sorted = row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                return Line(text: joinBlocks(sorted), bounds: bounds)
            }
            .sorted {
                if abs($0.bounds.midY - $1.bounds.midY) <= max(medianHeight * 0.35, 0.002) {
                    return $0.bounds.minX < $1.bounds.minX
                }
                return $0.bounds.midY > $1.bounds.midY
            }
    }

    private func bestRowIndex(for rect: CGRect, rowBounds: [CGRect], medianHeight: CGFloat) -> Int? {
        var best: (index: Int, distance: CGFloat)?
        for (index, row) in rowBounds.enumerated() {
            let overlap = max(0, min(rect.maxY, row.maxY) - max(rect.minY, row.minY))
            let overlapRatio = overlap / max(min(rect.height, row.height), 0.000_1)
            let centerDistance = abs(rect.midY - row.midY)
            let belongs = overlapRatio >= 0.42 || centerDistance <= max(medianHeight * 0.48, 0.004)
            guard belongs else { continue }
            if best == nil || centerDistance < best!.distance {
                best = (index, centerDistance)
            }
        }
        return best?.index
    }

    private func joinBlocks(_ blocks: [RecognizedBlock]) -> String {
        guard let first = blocks.first else { return "" }
        var output = first.text
        var previous = first

        for block in blocks.dropFirst() {
            let gap = block.boundingBox.minX - previous.boundingBox.maxX
            let referenceHeight = max((block.boundingBox.height + previous.boundingBox.height) / 2, 0.000_1)
            if shouldInsertSpace(between: output, and: block.text, gap: gap, referenceHeight: referenceHeight) {
                output.append(" ")
            }
            output.append(block.text)
            previous = block
        }
        return output
    }

    private func layoutText(from lines: [Line]) -> String {
        let medianHeight = median(lines.map(\.bounds.height))
        var output = lines[0].text
        for index in 1..<lines.count {
            let separator = isParagraphBreak(lines[index - 1], lines[index], medianHeight: medianHeight) ? "\n\n" : "\n"
            output += separator + lines[index].text
        }
        return output
    }

    private func smartText(from lines: [Line]) -> String {
        let medianHeight = median(lines.map(\.bounds.height))
        var output = lines[0].text

        for index in 1..<lines.count {
            let previous = lines[index - 1]
            let current = lines[index]

            if isParagraphBreak(previous, current, medianHeight: medianHeight) {
                output += "\n\n" + current.text
                continue
            }

            if isListItem(previous.text) || isListItem(current.text) {
                output += "\n" + current.text
                continue
            }

            if canDehyphenate(output, nextLine: current.text) {
                output.removeLast()
                output += current.text
                continue
            }

            if shouldJoinWithoutSpace(output, current.text) {
                output += current.text
            } else {
                output += " " + current.text
            }
        }
        return output
    }

    private func isParagraphBreak(_ previous: Line, _ current: Line, medianHeight: CGFloat) -> Bool {
        let verticalGap = previous.bounds.minY - current.bounds.maxY
        let largeVerticalGap = verticalGap > max(medianHeight * 0.72, 0.008)
        let strongIndentChange = abs(previous.bounds.minX - current.bounds.minX) > max(medianHeight * 1.8, 0.045)
        return largeVerticalGap || (strongIndentChange && endsSentence(previous.text))
    }

    private func shouldInsertSpace(
        between lhs: String,
        and rhs: String,
        gap: CGFloat,
        referenceHeight: CGFloat
    ) -> Bool {
        guard let left = lhs.last, let right = rhs.first else { return false }
        if left.isWhitespace || right.isWhitespace { return false }
        if isCJK(left) || isCJK(right) { return false }
        if isOpeningPunctuation(left) || isClosingPunctuation(right) { return false }
        if gap <= referenceHeight * 0.08 { return false }
        if left.isLetterOrNumber && right.isLetterOrNumber { return true }
        return gap > referenceHeight * 0.28
    }

    private func shouldJoinWithoutSpace(_ lhs: String, _ rhs: String) -> Bool {
        guard let left = lhs.last, let right = rhs.first else { return true }
        if isCJK(left) || isCJK(right) { return true }
        if isOpeningPunctuation(left) || isClosingPunctuation(right) { return true }
        return false
    }

    private func canDehyphenate(_ lhs: String, nextLine rhs: String) -> Bool {
        guard lhs.last == "-", let first = rhs.first, first.isLowercase else { return false }
        let stem = lhs.dropLast().reversed().prefix { $0.isASCII && $0.isLetter }
        return stem.count >= 2
    }

    private func normalizedInlineWhitespace(_ text: String) -> String {
        text
            .replacingOccurrences(of: "[\\t\\r\\n ]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
    }

    private func isListItem(_ text: String) -> Bool {
        text.range(
            of: #"^(?:[-*•◦▪︎‣・]|\(?\d+[.)]|[A-Za-z][.)])\s*"#,
            options: .regularExpression
        ) != nil
    }

    private func endsSentence(_ text: String) -> Bool {
        guard let character = text.last else { return false }
        return "。！？.!?；;：:".contains(character)
    }

    private func isCJK(_ character: Character) -> Bool {
        character.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x3040...0x30FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
                 0xAC00...0xD7AF, 0xFF66...0xFF9F:
                return true
            default:
                return false
            }
        }
    }

    private func isOpeningPunctuation(_ character: Character) -> Bool {
        "([{（［｛「『【〈《“‘".contains(character)
    }

    private func isClosingPunctuation(_ character: Character) -> Bool {
        ")]},.?!:;％%）］｝、。！？：；」』】〉》”’".contains(character)
    }

    private func median(_ values: [CGFloat]) -> CGFloat {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return (sorted[middle - 1] + sorted[middle]) / 2
        }
        return sorted[middle]
    }
}

private extension Character {
    var isASCII: Bool {
        unicodeScalars.count == 1 && unicodeScalars.first!.isASCII
    }

    var isLetterOrNumber: Bool {
        unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) }
    }
}
