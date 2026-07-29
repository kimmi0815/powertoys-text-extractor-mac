import CoreGraphics
import CoreText
import Foundation
import TextExtractorCore

private struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}

private final class CheckSuite {
    private(set) var count = 0
    private(set) var failures: [String] = []

    func expect<T: Equatable>(_ actual: @autoclosure () -> T, equals expected: T, _ name: String) {
        count += 1
        let value = actual()
        if value != expected {
            failures.append("\(name): expected \(expected), got \(value)")
        }
    }

    func expect(_ condition: @autoclosure () -> Bool, _ name: String) {
        count += 1
        if !condition() {
            failures.append("\(name): condition was false")
        }
    }

    func finish() throws {
        guard failures.isEmpty else {
            throw CheckFailure(description: failures.joined(separator: "\n"))
        }
        print("TextExtractorCoreChecks: \(count) checks passed")
    }
}

private func recognizedBlock(
    _ text: String,
    x: CGFloat,
    y: CGFloat,
    width: CGFloat = 0.45,
    height: CGFloat = 0.10
) -> RecognizedBlock {
    RecognizedBlock(
        text: text,
        boundingBox: CGRect(x: x, y: y, width: width, height: height),
        confidence: 0.99
    )
}

private func runGeometryChecks(_ suite: CheckSuite) {
    let bounds = CGRect(x: 0, y: 0, width: 100, height: 80)
    let expected = CGRect(x: 10, y: 20, width: 60, height: 40)
    suite.expect(SelectionGeometry.normalizedRect(from: CGPoint(x: 10, y: 20), to: CGPoint(x: 70, y: 60), inside: bounds), equals: expected, "drag down-right")
    suite.expect(SelectionGeometry.normalizedRect(from: CGPoint(x: 70, y: 20), to: CGPoint(x: 10, y: 60), inside: bounds), equals: expected, "drag down-left")
    suite.expect(SelectionGeometry.normalizedRect(from: CGPoint(x: 10, y: 60), to: CGPoint(x: 70, y: 20), inside: bounds), equals: expected, "drag up-right")
    suite.expect(SelectionGeometry.normalizedRect(from: CGPoint(x: 70, y: 60), to: CGPoint(x: 10, y: 20), inside: bounds), equals: expected, "drag up-left")

    let clamped = SelectionGeometry.normalizedRect(
        from: CGPoint(x: 30, y: 20),
        to: CGPoint(x: 140, y: -20),
        inside: bounds
    )
    suite.expect(clamped, equals: CGRect(x: 30, y: 0, width: 70, height: 20), "display clamp")

    let source = SelectionGeometry.screenCaptureSourceRect(
        fromAppKitLocalRect: CGRect(x: 100, y: 200, width: 300, height: 120),
        displayHeight: 900
    )
    suite.expect(source, equals: CGRect(x: 100, y: 580, width: 300, height: 120), "coordinate conversion")

    suite.expect(
        SelectionGeometry.pixelSize(for: CGRect(x: 0, y: 0, width: 101.25, height: 50.1), scale: 2),
        equals: CGSize(width: 203, height: 101),
        "Retina 2x output size"
    )
    suite.expect(
        SelectionGeometry.pixelSize(for: CGRect(x: 0, y: 0, width: 101, height: 51), scale: 1.5),
        equals: CGSize(width: 152, height: 77),
        "fractional display scale"
    )

    let screenSelection = ScreenSelection(
        displayID: 42,
        rectInDisplayPoints: CGRect(x: 80, y: 60, width: -50, height: -20),
        scale: 1.5
    )
    suite.expect(screenSelection.rectInDisplayPoints, equals: CGRect(x: 30, y: 40, width: 50, height: 20), "selection standardization")
    suite.expect(screenSelection.scale, equals: 1.5, "selection retains display scale")
}

private func runFormatterChecks(_ suite: CheckSuite) {
    let formatter = TextFormatter()

    suite.expect(formatter.format([
        recognizedBlock("third", x: 0.1, y: 0.54),
        recognizedBlock("first", x: 0.1, y: 0.80),
        recognizedBlock("second", x: 0.1, y: 0.67)
    ], mode: .preserveLayout), equals: "first\nsecond\nthird", "line order")

    suite.expect(formatter.format([
        recognizedBlock("world", x: 0.34, y: 0.80, width: 0.18),
        recognizedBlock("Hello", x: 0.10, y: 0.80, width: 0.18)
    ], mode: .smart), equals: "Hello world", "same-line fragments")

    suite.expect(formatter.format([
        recognizedBlock("画面上の日本語を", x: 0.1, y: 0.80),
        recognizedBlock("すばやく認識します。", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "画面上の日本語をすばやく認識します。", "Japanese soft wrap")

    suite.expect(formatter.format([
        recognizedBlock("Recognize text", x: 0.1, y: 0.80),
        recognizedBlock("without a network.", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "Recognize text without a network.", "English soft wrap")

    suite.expect(formatter.format([
        recognizedBlock("An inter-", x: 0.1, y: 0.80),
        recognizedBlock("national example", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "An international example", "English dehyphenation")

    suite.expect(formatter.format([
        recognizedBlock("Paragraph one.", x: 0.1, y: 0.80),
        recognizedBlock("Paragraph two.", x: 0.1, y: 0.42)
    ], mode: .smart), equals: "Paragraph one.\n\nParagraph two.", "paragraph gap")

    suite.expect(formatter.format([
        recognizedBlock("• First", x: 0.1, y: 0.80),
        recognizedBlock("• Second", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "• First\n• Second", "list rows")

    suite.expect(formatter.format([
        recognizedBlock("一行目", x: 0.1, y: 0.80),
        recognizedBlock("二行目", x: 0.1, y: 0.66)
    ], mode: .preserveLayout), equals: "一行目\n二行目", "preserve layout")

    suite.expect(formatter.format([
        recognizedBlock("Cafe\u{301}   text\n", x: 0.1, y: 0.80)
    ], mode: .smart), equals: "Café text", "Unicode normalization")

    suite.expect(formatter.format([
        recognizedBlock("Vision OCR", x: 0.1, y: 0.80),
        recognizedBlock("で日本語を認識します。", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "Vision OCRで日本語を認識します。", "mixed Japanese and English")

    suite.expect(formatter.format([
        recognizedBlock("well-", x: 0.1, y: 0.80),
        recognizedBlock("Known term", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "well- Known term", "ambiguous hyphen preserved")

    suite.expect(formatter.format([
        recognizedBlock("Распознавание русского", x: 0.1, y: 0.80),
        recognizedBlock("текста без сети.", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "Распознавание русского текста без сети.", "Russian soft wrap")

    suite.expect(formatter.format([
        recognizedBlock("Розпізнавання українського", x: 0.1, y: 0.80),
        recognizedBlock("тексту без мережі.", x: 0.1, y: 0.66)
    ], mode: .smart), equals: "Розпізнавання українського тексту без мережі.", "Ukrainian soft wrap")
}

private func runGenerationChecks(_ suite: CheckSuite) {
    let gate = GenerationGate()
    let first = gate.begin()
    suite.expect(gate.accepts(first), "first generation accepted")
    let second = gate.begin()
    suite.expect(!gate.accepts(first), "stale generation rejected")
    suite.expect(gate.accepts(second), "latest generation accepted")
    gate.invalidate()
    suite.expect(!gate.accepts(second), "invalidated generation rejected")
}

private func makeVisionCheckImage(text: String, fontName: String) -> CGImage? {
    let width = 920
    let height = 120
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let font = CTFontCreateWithName(fontName as CFString, 44, nil)
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
    ]
    context.textPosition = CGPoint(x: 22, y: 35)
    let textLine = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    CTLineDraw(textLine, context)
    return context.makeImage()
}

private func runVisionChecks(_ suite: CheckSuite) async throws {
    let supported = VisionTextRecognizer.supportedLanguages()
    let cases = [
        (name: "English", text: "Text Extractor", font: "Helvetica Neue"),
        (name: "Japanese", text: "日本語 OCR", font: "HiraginoSans-W3"),
        (name: "Russian", text: "Русский текст", font: "Helvetica Neue"),
        (name: "Ukrainian", text: "Українська мова", font: "Helvetica Neue")
    ]

    let recognizer = VisionTextRecognizer()
    for testCase in cases {
        guard let image = makeVisionCheckImage(text: testCase.text, fontName: testCase.font) else {
            throw CheckFailure(description: "could not create \(testCase.name) Vision check image")
        }
        let blocks: [RecognizedBlock]
        do {
            blocks = try await recognizer.recognize(image)
        } catch {
            let cocoaError = error as NSError
            throw CheckFailure(
                description: "\(testCase.name) Vision OCR failed: \(cocoaError.domain) \(cocoaError.code) \(cocoaError.userInfo)"
            )
        }
        let recognized = blocks.map(\.text).joined(separator: " ")
        suite.expect(
            recognized.localizedCaseInsensitiveContains(testCase.text),
            "Vision recognizes \(testCase.name) (supported=\(supported), recognized=\(recognized))"
        )
    }
}

@main
private enum TextExtractorCoreChecks {
    static func main() async {
        let arguments = ProcessInfo.processInfo.arguments
        let resultFile: String? = arguments.firstIndex(of: "--result-file").flatMap { index in
            arguments.indices.contains(index + 1) ? arguments[index + 1] : nil
        }
        let suite = CheckSuite()
        runGeometryChecks(suite)
        runFormatterChecks(suite)
        runGenerationChecks(suite)

        do {
            if arguments.contains("--vision") {
                try await runVisionChecks(suite)
            }
            try suite.finish()
            writeResult("TextExtractorCoreChecks: \(suite.count) checks passed", to: resultFile)
        } catch {
            writeResult("\(error)", to: resultFile)
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    private static func writeResult(_ result: String, to path: String?) {
        guard let path else { return }
        try? Data((result + "\n").utf8).write(to: URL(fileURLWithPath: path), options: .atomic)
    }
}
