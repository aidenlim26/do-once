import Foundation

/// Closed, source-bound calculations for plain numerical answers. Do not
/// reinterpret arbitrary worked solutions or invent assumptions from a reply.
enum Mathematics {
    static let unsupported = Blocked(
        "Use one positive integer square root, one linear equation, or a supported formula on its own. Keep explanations separate."
    )
    static func apply(_ reply: String, _ intent: Intent, _ choice: Choice) throws -> String {
        let text = reply.trimmed
        let request = intent.source.lowercased().replacingOccurrences(of: "−", with: "-")
        guard request.utf8.count <= 1024, text.utf8.count <= 1024 else { throw unsupported }
        switch choice {
        case .exactRoot, .decimalRoot:
            guard text.matches(#"^(?:[0-9]{1,10}(?:\.[0-9]{1,12})?|(?:\d+ ?(?:× ?)?)?√\d+|sqrt\(\d+\))$"#) else {
                throw unsupported
            }
            let rows = request.groups(#"(?:square root of |√|sqrt\()([0-9]{1,9})\)?[?.!]?$"#)
            guard rows.count == 1, let input = rows.first, let n = Int(input[1]),
                request.filter(\.isNumber) == input[1],
                !request.matches(
                    #"\b(?:negative|twice|double|triple|half|minus|plus|multiply|times|squared|reciprocal|opposite)\b"#
                )
            else { throw unsupported }
            let root = Double(n).squareRoot()
            if choice == .decimalRoot {
                return String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), root)
            }
            if n < 2 { return String(n) }
            for factor in stride(from: Int(root), through: 1, by: -1) where n % (factor * factor) == 0 {
                let rest = n / (factor * factor)
                if rest == 1 { return String(factor) }
                return (factor == 1 ? "" : String(factor)) + "√" + String(rest)
            }
            throw unsupported
        case .rearrange, .solutionOnly:
            let equation =
                #"(?<![\w\d+\-./])(-?[0-9]{0,6})([xyz])\s*([+-])\s*([0-9]{1,6})\s*=\s*(-?[0-9]{1,6})[?.!]?$"#
            guard let row = request.groups(equation).first, request.filter(\.isNumber) == row[0].filter(\.isNumber),
                let coefficient = Int(row[1] == "" ? "1" : row[1] == "-" ? "-1" : row[1]), coefficient != 0,
                let offset = Int(row[4]), let rhs = Int(row[5]),
                text.matches(#"^[\dxyz= +−\-/.()\n]+$"#), text.contains(row[2]), text.contains("="),
                !text.contains(where: { $0.isLetter && String($0) != row[2] })
            else { throw unsupported }
            let variable = row[2]
            let target = rhs + (row[3] == "+" ? -offset : offset)
            var a = abs(target)
            var b = abs(coefficient)
            while b != 0 { (a, b) = (b, a % b) }
            let numerator = (coefficient < 0 ? -target : target) / a
            let denominator = abs(coefficient) / a
            let solution = variable + " = " + String(numerator) + (denominator == 1 ? "" : "/\(denominator)")
            if choice == .solutionOnly { return solution }
            let step = row[1] + variable + " = " + String(rhs) + (row[3] == "+" ? " − " : " + ") + String(offset)
            return step + " = \(target)\n" + solution
        case .workedExample, .generalRule:
            // A known equation and a matching, reproducible illustrative example.
            // Do not remove a user's own numerical data or replace an explanation.
            let forms = [
                ("simple interest", "I = P × r × t", "Example: 200 × 0.05 × 3 = 30 in simple interest."),
                ("area of a rectangle", "A = l × w", "Example: 6 × 4 = 24 square units."),
                ("area of a triangle", "A = b × h / 2", "Example: 6 × 4 / 2 = 12 square units."),
            ]
            guard let form = forms.first(where: { request.contains($0.0) }),
                !request.contains(where: \.isNumber)
            else { throw unsupported }
            let base = form.1
            let example = base + "\n" + form.2
            guard text == base || text == base + "." || text == example else { throw unsupported }
            return choice == .workedExample ? example : base
        default: throw unsupported
        }
    }
}
