import Foundation

/// A local text preview only. No file-system access, packaging, sending or sharing.
enum Delivery {
    static let invalid = Blocked(
        "Give one list of unique plain filenames, e.g. “I have Report.pdf and Data.xlsx.” DoOnce can only check text lists."
    )
    static let supported = Set([
        "pdf", "docx", "pptx", "key", "pages", "png", "jpg", "jpeg", "txt", "md", "csv", "xlsx", "xls", "numbers",
        "ods",
    ])
    static let sheets = Set(["xlsx", "xls", "numbers", "ods", "csv"])
    static let file = #"[A-Za-z0-9][A-Za-z0-9_-]{0,78}\.[A-Za-z0-9]{1,7}"#

    static func render(_ reply: String, _ intent: Intent) throws -> String {
        let raw = intent.source
        guard raw.utf8.count <= 2048, reply.utf8.count <= 4096, !raw.contains("/"), !raw.contains("\\") else {
            throw invalid
        }
        let list =
            #"(?i)(?:^|\bi have |\bfor |\bfiles?: )("# + file + #"(?:(?:, (?:and )?| and )"# + file
            + #")*)(?=[.?!]?(?:$|\s))"#
        let extracted = raw.groups(list)
        guard extracted.count == 1, let series = extracted.first?[1] else { throw invalid }
        let files = series.groups(file).map { $0[0] }
        guard !files.isEmpty, files.count <= 40, files.count == raw.groups(file).count,
            Set(files.map { $0.lowercased() }).count == files.count,
            files.allSatisfy({ supported.contains(ext($0)) })
        else { throw invalid }
        var seen = Set<String>()
        for line in reply.trimmed.components(separatedBy: "\n") {
            guard let parts = line.trimmed.groups(#"^(?:[-•] )?(?:([A-Za-z0-9]{1,7})/)?("# + file + #")$"#).first,
                files.contains(parts[2]), seen.insert(parts[2]).inserted,
                parts[1].isEmpty || parts[1].lowercased() == ext(parts[2])
            else { throw invalid }
        }
        let excluded = intent.choices.contains(.excludeSheets)
        let grouped = intent.choices.contains(.byType)
        var result = files.filter { !excluded || !sheets.contains(ext($0)) }
        guard !result.isEmpty else { throw Blocked("No files remain after excluding spreadsheets.") }
        if grouped {
            result.sort { ext($0) < ext($1) }
            result = result.map { ext($0).uppercased() + "/" + $0 }
        }
        return result.joined(separator: "\n")
    }
    private static func ext(_ name: String) -> String {
        String(name.split(separator: ".").last ?? "").lowercased()
    }
}
