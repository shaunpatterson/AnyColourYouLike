import AnyColourFuzzing
import Foundation

// Tries the app with made-up files, messages and work. Usage:
//
//     anycolour-fuzz [--minutes 60] [--jobs 4] [--seed 1] [target ...]   a campaign, spread over the targets
//     anycolour-fuzz replay TARGET SEED                                  one case again, telling what it does
//     anycolour-fuzz replay TARGET FILE                                  the same for a case that was made smaller
//
// Cases run in processes of their own, which may crash, hang or run out of memory without ending the campaign.

setvbuf(stdout, nil, _IOLBF, 0)
var arguments = Array(CommandLine.arguments.dropFirst())

@MainActor
func option(_ name: String, or usual: Double) -> Double {
    guard let at = arguments.firstIndex(of: "--\(name)"), at + 1 < arguments.count else { return usual }
    defer { arguments.removeSubrange(at...(at + 1)) }
    return Double(arguments[at + 1]) ?? usual
}

@MainActor
func target(_ name: String) -> FuzzTarget {
    guard let found = FuzzTarget.named(name) else {
        print("There is no target “\(name)”. There are: \(FuzzTarget.all.map(\.name).joined(separator: ", ")).")
        exit(EX_USAGE)
    }
    return found
}

switch arguments.first {
case "work" where arguments.count == 5:
    let (first, seconds) = (UInt64(arguments[2]) ?? 0, Double(arguments[4]) ?? 0)
    await Worker(target(arguments[1])).run(from: first, count: Int(arguments[3]) ?? 0, seconds: seconds)
case "shrink" where arguments.count == 5:
    await Worker(target(arguments[1])).shrink(arguments[2], arguments[4], seconds: Double(arguments[3]) ?? 0)
case "draw" where arguments.count == 3:
    await Worker(target(arguments[1])).tellNumbers(of: arguments[2])
case "replay" where arguments.count == 3:
    await Worker(target(arguments[1])).replay(arguments[2])
default:
    let campaign = Campaign(
        minutes: option("minutes", or: 1), jobs: Int(option("jobs", or: 4)), seed: UInt64(option("seed", or: 1)))
    let names = arguments.isEmpty ? FuzzTarget.all.map(\.name) : arguments.map { target($0).name }
    exit(await campaign.run(names) ? EXIT_SUCCESS : EXIT_FAILURE)
}
