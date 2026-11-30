import Cocoa

/// What we know about one Antigravity conversation, read from its transcript (.jsonl).
/// Anything that isn't known for sure stays empty, and the details view hides it.
struct SessionDetails: Equatable {
    var model = ""            // e.g. "gemini-3.8-flash-medium", from the latest reply
    var contextTokens = 0     // tokens in the context window as of the latest reply
    var lastReply: Date?
    var project = ""
    var branch = ""

    static let efforts: Set<String> = ["minimal", "low", "medium", "high", "xhigh", "max"]

    /// Antigravity puts the reasoning effort at the end of the model id: gemini-4-hydrogen-high.
    var effort: String {
        let last = model.split(separator: "-").last.map(String.init) ?? ""
        return Self.efforts.contains(last) ? last : ""
    }

    var modelName: String { Self.prettyModel(model) }

    /// "gemini-3.8-flash-medium" -> "Gemini 3.8 Flash", "claude-opus-4-6-thinking" -> "Claude Opus 4.6",
    /// "gpt-oss-120b-medium" -> "GPT-OSS 120B". Anything unexpected is shown as it is.
    static func prettyModel(_ id: String) -> String {
        var parts = id.split(separator: "-").map(String.init)
        while let last = parts.last, efforts.contains(last) || last == "thinking" || last.range(of: "^[0-9]{8}$", options: .regularExpression) != nil {
            parts.removeLast()
        }
        guard !parts.isEmpty, id.range(of: "^[a-z0-9.-]+$", options: .regularExpression) != nil else { return id }
        if id == "auto" { return "Auto" }
        let isNumber = { (p: String) in !p.isEmpty && p.allSatisfy { $0.isNumber || $0 == "." } }
        var words: [String] = []
        var i = 0
        while i < parts.count {
            let p = parts[i]
            if isNumber(p) {   // claude-opus-4-6: version numbers split by dashes
                var v = [p]
                while i + 1 < parts.count, isNumber(parts[i + 1]), parts[i + 1].count <= 2, v.count < 3 { v.append(parts[i + 1]); i += 1 }
                words.append(v.joined(separator: "."))
            } else if ["gpt", "oss"].contains(p) {
                if let prev = words.last, prev == "GPT" { words[words.count - 1] = "GPT-OSS" } else { words.append(p.uppercased()) }
            } else if p.range(of: "^[0-9.]+[bkm]$", options: .regularExpression) != nil {
                words.append(p.uppercased())   // parameter counts: 120b -> 120B
            } else {
                words.append(p.prefix(1).uppercased() + p.dropFirst())
            }
            i += 1
        }
        return words.joined(separator: " ")
    }
}

/// Reads transcripts incrementally (only the bytes appended since the last read).
final class TranscriptReader {
    private struct Cache {
        var offset: UInt64 = 0
        var details = SessionDetails()
        var tail = Data()
    }
    private var cache: [String: Cache] = [:]
    private let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    /// nil until the transcript exists.
    func details(transcript path: String) -> SessionDetails? {
        guard !path.isEmpty, let fh = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? fh.close() }
        var c = cache[path] ?? Cache()
        let size = (try? fh.seekToEnd()) ?? 0
        if size < c.offset { c = Cache() }   // file was rewritten
        if size > c.offset {
            try? fh.seek(toOffset: c.offset)
            let new = fh.readDataToEndOfFile()
            c.offset += UInt64(new.count)
            var lines = (c.tail + new).split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            c.tail = Data(lines.removeLast())   // keep any half-written last line for next time
            for line in lines where !line.isEmpty { apply(Data(line), to: &c) }
        }
        cache[path] = c
        return c.details
    }

    /// Model replies are PLANNER_RESPONSE steps; newer Antigravity versions record the model and
    /// token counts on each one.
    private func apply(_ line: Data, to c: inout Cache) {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              obj["type"] as? String == "PLANNER_RESPONSE", let model = obj["model"] as? String, !model.isEmpty else { return }
        let n = { (k: String) in (obj[k] as? Int) ?? 0 }
        c.details.model = model
        c.details.lastReply = (obj["created_at"] as? String).flatMap(iso.date)
        let ctx = n("input_tokens") + n("cache_read_tokens") + n("cache_creation_tokens")
        if ctx > 0 { c.details.contextTokens = ctx }
    }
}

func compactTokens(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: n % 1_000_000 == 0 ? "%.0fM" : "%.1fM", Double(n) / 1_000_000) }
    if n >= 1000 { return "\(Int((Double(n) / 1000).rounded()))k" }
    return "\(n)"
}

enum DetailsRenderer {
    private static let labelFont = NSFont.systemFont(ofSize: 9, weight: .semibold)
    private static let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)

    static func draw(_ c: CGContext, bounds: CGRect, details d: SessionDetails?) {
        var x = bounds.minX + 54
        guard let d, d != SessionDetails() else {
            text("No details for this conversation yet", NSFont.systemFont(ofSize: 12), .init(white: 1, alpha: 0.6),
                 at: NSPoint(x: x, y: bounds.midY - 8))
            return
        }
        var first = true
        func chip(_ label: String, _ value: String, maxWidth: CGFloat = .greatestFiniteMagnitude) {
            let room = min(maxWidth, bounds.maxX - 4 - x - (first ? 0 : 17))
            guard room > 24 else { return }
            if !first {
                c.setFillColor(CGColor(gray: 1, alpha: 0.15))
                c.fill(CGRect(x: x + 8, y: bounds.minY + 5, width: 1, height: bounds.height - 10))
                x += 17
            }
            first = false
            text(label, labelFont, NSColor(white: 1, alpha: 0.45), at: NSPoint(x: x, y: bounds.minY + 1), maxWidth: room)
            text(value, valueFont, .white, at: NSPoint(x: x, y: bounds.minY + 13), maxWidth: room)
            x += min(room, ceil(max(width(label, labelFont), width(value, valueFont))))
        }

        if !d.model.isEmpty { chip(d.effort.isEmpty ? "MODEL" : "MODEL · \(d.effort.uppercased())", d.modelName, maxWidth: 150) }
        if d.contextTokens > 0 { chip("CONTEXT", compactTokens(d.contextTokens)) }
        if let r = d.lastReply { chip("LAST REPLY", ago(r)) }
        if !d.project.isEmpty { chip("PROJECT", d.project + (d.branch.isEmpty ? "" : " (\(d.branch))")) }
    }

    private static func ago(_ date: Date) -> String {
        let s = Int(max(0, Date().timeIntervalSince(date)))
        if s < 60 { return "just now" }
        if s < 3600 { return "\(s / 60)m ago" }
        if s < 86400 { return "\(s / 3600)h \(s % 3600 / 60)m ago" }
        return "\(s / 86400)d ago"
    }

    private static func width(_ s: String, _ f: NSFont) -> CGFloat {
        NSAttributedString(string: s, attributes: [.font: f]).size().width
    }

    private static func text(_ s: String, _ f: NSFont, _ col: NSColor, at p: NSPoint, maxWidth: CGFloat = .greatestFiniteMagnitude) {
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let a = NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: col, .paragraphStyle: para])
        if maxWidth < .greatestFiniteMagnitude {
            a.draw(with: NSRect(x: p.x, y: p.y, width: maxWidth, height: f.pointSize + 5), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        } else {
            a.draw(at: p)
        }
    }
}
