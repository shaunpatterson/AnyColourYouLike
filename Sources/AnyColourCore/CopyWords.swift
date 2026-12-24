import Foundation

/// What is said before, during and after syncing.
public extension CopyFacts {
    /// What syncing with a folder that is already in use will do.
    func words(for survey: SyncSurvey) -> String {
        let new = survey.boards - survey.alreadyHere
        let target = boards.isEmpty ? "this \(device)" : "your \(boards.count)"
        var parts: [String] = []
        if survey.boards == 0 {
            parts = ["This folder is in use by another device. Its boards will be added to \(target)."]
        } else {
            let (count, them) = (CopyClock.count(survey.boards, "board"), survey.boards == 1 ? "It" : "They")
            if survey.alreadyHere == 0 {
                parts = ["This folder has \(count). \(them) will be added to \(target)."]
            } else if new == 0 {
                parts = ["This folder has \(count), and \(survey.boards == 1 ? "it is" : "all are") here already."]
            } else {
                parts = [
                    "This folder has \(count), and \(survey.alreadyHere) of them "
                        + "\(survey.alreadyHere == 1 ? "is" : "are") here already. The other"
                        + "\(new == 1 ? "" : " \(new)") will be added to \(target)."
                ]
            }
        }
        if !survey.isWhole { parts.append("There may be more, as not everything in the folder can be read yet.") }
        return (parts + ["Nothing here is removed."]).joined(separator: " ")
    }

    /// `inFolder` counts the boards of every device.
    func afterSync(inFolder: Int) -> String {
        "\(CopyClock.count(boards.count, "board")) here, \(inFolder) in the folder."
    }

    /// `nil` if there are no boards to be worried about.
    var afterStopping: String? {
        switch boards.count {
        case 0: nil
        case 1: "Your board is still on this \(device)."
        default: "Your \(boards.count) boards are still on this \(device)."
        }
    }
}
