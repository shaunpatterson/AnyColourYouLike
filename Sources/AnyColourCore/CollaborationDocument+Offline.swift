import Foundation

/// A board as another device left it, and what that device knew at the time.
struct OfflineEdits: Sendable {
    var state: CollaborationState
    var seen: SyncVector
    /// Writes that device found had lost to others made at the same time.
    var overruled: Set<CollaborationStamp>
}

/// Whether bringing two replicas together put something out of sight.
struct OfflineOutcome {
    var mineLost = false
    var theirsLost = false
    /// The writes that lost.
    var overruled: Set<CollaborationStamp> = []
}

extension CollaborationDocument {
    /// Like `merge`, for replicas that were edited apart. While sharing live, a clash is a moment's surprise
    /// that people see happen. Here it may be a day's work, so an edit beats a deletion made without
    /// knowing of it, and the outcome says when one edit replaced another.
    mutating func merge(_ theirs: OfflineEdits, knowing seen: SyncVector) -> OfflineOutcome {
        let mine = state
        let latest = max(clock, theirs.state.clock)
        var join = OfflineJoin(
            seen: seen, theirs: theirs, stamp: CollaborationStamp(clock: latest + 1, peer: peer))
        join.fields(&state.fields, theirs.state.fields)
        join.list(&state.items, theirs.state.items)
        join.list(&state.layers, theirs.state.layers)
        join.list(&state.scenes, theirs.state.scenes)
        for (id, strokes) in theirs.state.strokes {
            join.list(&state.strokes[id, default: CollaborationList()], strokes)
            guard state.strokes[id]?.ordered.isEmpty == true else { continue }
            // Ink erased on one device and, say, commented on in the other.
            if let cell = mine.items.cells[id], !theirs.seen.covers(cell.stamp) {
                join.revive(mine.strokes[id], in: &state.strokes[id, default: CollaborationList()])
            } else if let cell = theirs.state.items.cells[id], !seen.covers(cell.stamp) {
                join.revive(strokes, in: &state.strokes[id, default: CollaborationList()])
            }
        }
        clock = join.hasRevived ? latest + 1 : latest
        return join.outcome
    }
}

/// Joins the parts of two replicas, noticing writes made at the same time: neither device had seen the other's.
private struct OfflineJoin {
    let seen: SyncVector
    let theirs: OfflineEdits
    /// For what is brought back.
    let stamp: CollaborationStamp
    var outcome = OfflineOutcome()
    var hasRevived = false

    mutating func list<ID, Value>(
        _ mine: inout CollaborationList<ID, Value>, _ other: CollaborationList<ID, Value>
    ) {
        var edited: [(id: ID, value: Value)] = []
        var unmade: [(id: ID, value: Value)] = []
        for cell in other.cells.values {
            guard let current = mine.cells[cell.id], current.stamp != cell.stamp, current.value != cell.value
            else { continue }
            if current.isAlive == cell.isAlive {
                var theyWin = (cell.life, cell.stamp) > (current.life, current.stamp)
                let (winner, loser) = theyWin ? (cell, current) : (current, cell)
                // A smaller file is no reason to lose what somebody did to the item meanwhile.
                if areApart(current.stamp, cell.stamp), let value = loser.value,
                    SmallerCopy.isOnlyThat(winner.value, of: value)
                {
                    unmade.append((cell.id, value))
                    theyWin.toggle()
                }
                note(current.stamp, against: cell.stamp, theyWin: theyWin)
            } else if areApart(current.stamp, cell.stamp), let value = current.value ?? cell.value {
                edited.append((cell.id, value))
            }
        }
        mine.join(other)
        for (id, value) in edited where mine.cells[id]?.isAlive == false {
            mine.revive(id, as: value, at: stamp)
            hasRevived = true
        }
        for (id, value) in unmade {
            mine.write(value, to: id, at: stamp)
            hasRevived = true
        }
    }

    mutating func fields(_ mine: inout CollaborationFields, _ other: CollaborationFields) {
        note(mine.title, other.title)
        note(mine.background, other.background)
        note(mine.showsGrid, other.showsGrid)
        note(mine.paper, other.paper)
        note(mine.appearance, other.appearance)
        note(mine.scale, other.scale)
        mine.join(other)
    }

    /// Brings back the strokes that `edited` still has.
    mutating func revive(
        _ edited: CollaborationList<CollaborationStrokeKey, Stroke>?,
        in strokes: inout CollaborationList<CollaborationStrokeKey, Stroke>
    ) {
        for (id, stroke) in edited?.ordered ?? [] {
            strokes.revive(id, as: stroke, at: stamp)
            hasRevived = true
        }
    }

    private mutating func note<Value>(_ mine: CollaborationRegister<Value>?, _ other: CollaborationRegister<Value>?) {
        guard let mine, let other, mine.stamp != other.stamp, mine.value != other.value else { return }
        note(mine.stamp, against: other.stamp, theyWin: other.stamp > mine.stamp)
    }

    private mutating func note(
        _ mine: CollaborationStamp, against other: CollaborationStamp, theyWin: Bool
    ) {
        if areApart(mine, other) {
            outcome.overruled.insert(theyWin ? mine : other)
            if theyWin { outcome.mineLost = true } else { outcome.theirsLost = true }
        } else if theyWin, theirs.overruled.contains(mine) {
            // Another device settled this one, and only that device would otherwise have the losing side.
            outcome.mineLost = true
        }
    }

    private func areApart(_ mine: CollaborationStamp, _ other: CollaborationStamp) -> Bool {
        !seen.covers(other) && !theirs.seen.covers(mine)
    }
}
