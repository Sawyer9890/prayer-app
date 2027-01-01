import SwiftUI

/// The demo's line icons, drawn from their original SVG path data.
enum Icon {
    case today, explore, journey, chevron, back, gear, trash, mic, lock, calendar, heart, leaf, hand

    private var path: String {
        switch self {
        case .today: "M3 18h18M6 15c0-3.314 2.686-6 6-6c3.314 0 6 2.686 6 6M12 3v3M3 7l2 2M21 7l-2 2"
        case .explore: "M12 2l3 7 7 3-7 3-3 7-3-7-7-3 7-3Z"
        case .journey: "M4 4h6q2 0 2 2q0-2 2-2h6v15h-6q-2 0-2 2q0-2-2-2H4ZM12 6v15"
        case .chevron: "M15 5l-7 7 7 7"
        case .back: "M14 3L6 11l8 8"
        case .gear:
            "M10 2h4l1 3 2 1 3-1 2 4-2 2v2l2 2-2 4-3-1-2 1-1 3h-4l-1-3-2-1-3 1-2-4 2-2v-2L2 9l2-4 3 1 2-1z"
                + "M9 12c0-1.657 1.343-3 3-3c1.657 0 3 1.343 3 3c0 1.657-1.343 3-3 3c-1.657 0-3-1.343-3-3z"
        case .trash: "M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7m4-7v7"
        case .mic:
            "M8 6c0-2.209 1.791-4 4-4c2.209 0 4 1.791 4 4v5c0 2.209-1.791 4-4 4c-2.209 0-4-1.791-4-4z"
                + "M5 10v2c0 3.866 3.134 7 7 7c3.866 0 7-3.134 7-7v-2M12 19v3m-4 0h8"
        case .lock: "M3 9h14v11h-14zM6 9V6c0-2.209 1.791-4 4-4c2.209 0 4 1.791 4 4v3"
        case .calendar: "M4 5h16v15H4ZM8 3v4m8-4v4M4 10h16M9 15l2 2 4-4"
        case .heart: "M12 21C-8 9 6 0 12 8C18 0 32 9 12 21Z"
        case .leaf:
            "M8 42Q23 26 38 6M18 30Q4 28 8 13Q20 15 18 30ZM23 24Q33 15 43 23Q35 34 23 24ZM28 19Q24 6 42 3Q42 16 28 19Z"
        case .hand:
            "M14 87L33 67Q37 62 40 48L55 12Q57 8 60 13V62Q59 73 48 79L35 94M40 54L51 40Q56 37 56 43L49 60L43 66"
                + "M13 81L39 99M8 88L32 105"
        }
    }

    private var box: CGSize {
        switch self {
        case .back, .lock: CGSize(width: 20, height: 22)
        case .leaf: CGSize(width: 48, height: 48)
        case .hand: CGSize(width: 120, height: 120)
        default: CGSize(width: 24, height: 24)
        }
    }

    /// `line` is the stroke width in the icon's own units, so it scales with the icon.
    func view(width: CGFloat, line: CGFloat = 1.5) -> some View {
        let scale = width / box.width
        return SVGPath(path)
            .path(scale: scale)
            .stroke(style: StrokeStyle(lineWidth: line * scale, lineCap: .round, lineJoin: .round))
            .frame(width: width, height: box.height * scale)
            .accessibilityHidden(true)
    }
}

/// Reads the SVG path commands that the icons use: M L H V Q C Z and their relative forms.
struct SVGPath {
    private let path: Path

    init(_ data: String) {
        var path = Path()
        var numbers: [CGFloat] = []
        var command: Character = "M"
        var point = CGPoint.zero
        var start = CGPoint.zero

        func flush() {
            let isRelative = command.isLowercase
            var kind = Character(command.uppercased())
            if kind == "Z" {
                path.closeSubpath()
                point = start
                return
            }
            let count = ["M": 2, "L": 2, "H": 1, "V": 1, "Q": 4, "C": 6][kind] ?? 2
            var index = 0
            while index + count <= numbers.count {
                let values = numbers[index..<index + count].map { $0 }
                let origin = isRelative ? point : .zero
                let points = stride(from: 0, to: count - 1, by: 2).map {
                    CGPoint(x: origin.x + values[$0], y: origin.y + values[$0 + 1])
                }
                switch kind {
                case "M":
                    point = points[0]
                    start = point
                    path.move(to: point)
                    kind = "L"  // further pairs after a move are lines
                case "H":
                    point.x = origin.x + values[0]
                    path.addLine(to: point)
                case "V":
                    point.y = origin.y + values[0]
                    path.addLine(to: point)
                case "Q":
                    point = points[1]
                    path.addQuadCurve(to: point, control: points[0])
                case "C":
                    point = points[2]
                    path.addCurve(to: point, control1: points[0], control2: points[1])
                default:
                    point = points[0]
                    path.addLine(to: point)
                }
                index += count
            }
        }

        var number = ""
        func endNumber() {
            if let value = Double(number) { numbers.append(CGFloat(value)) }
            number = ""
        }
        var hasCommand = false
        for character in data {
            if character.isLetter {
                endNumber()
                if hasCommand { flush() }
                numbers = []
                command = character
                hasCommand = true
            } else if character == "-" {
                endNumber()
                number = "-"
            } else if character == " " || character == "," {
                endNumber()
            } else {
                number.append(character)
            }
        }
        endNumber()
        if hasCommand { flush() }
        self.path = path
    }

    func path(scale: CGFloat) -> Path { path.applying(CGAffineTransform(scaleX: scale, y: scale)) }

    var bounds: CGRect { path.boundingRect }
}
