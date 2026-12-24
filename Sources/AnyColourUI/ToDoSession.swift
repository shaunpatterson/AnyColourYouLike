import AnyColourCore
import Foundation
import Observation

/// The To Do list: what is still to be done on every board, and the reminders of it.
@MainActor
@Observable
final class ToDoSession {
    /// Whether the list should be in sight, or the board it has led to. New each time, so that asking twice counts.
    struct Sight: Equatable {
        private let id = UUID()
        let isList: Bool

        init(isList: Bool) { self.isList = isList }
    }

    struct Part: Identifiable {
        let id: ToDo.Part
        let toDos: [ToDo]
    }

    /// `nil` until the boards have been looked through for the first time.
    private(set) var list: ToDoList?
    /// Lines ticked since the list was opened, which stay in it so that a slip can be put right.
    private(set) var ticked: [ToDo] = []
    /// Lines whose tick is on its way off.
    private var unticking: Set<ToDo.ID> = []
    private(set) var today: DueDate
    var sight: Sight?
    let reminders: ReminderSession

    /// The app whose library this is.
    @ObservationIgnored weak var model: AppModel? {
        didSet { reminders.onOpen = { [weak model] toDo in Task { await model?.open(toDo) } } }
    }
    /// Lines being ticked, which their boards may not say yet.
    @ObservationIgnored private var ticking: Set<ToDo.ID> = []
    @ObservationIgnored let index: ToDoIndex
    @ObservationIgnored var clock = WallClock()
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var needsAnother = false

    init(library: Library, reminders: ReminderSession) {
        (index, self.reminders) = (ToDoIndex(library: library), reminders)
        today = WallClock().today
    }

    // MARK: Keeping up

    /// Something has changed: a board, the settings or the date. Costs nothing while nobody wants to know.
    func follow() {
        guard model?.filter == .toDo || reminders.isOn else { return }
        Task { await update() }
    }

    /// Returns once the list has everything that has changed so far.
    func update() async {
        if let running {
            needsAnother = true
            await running.value
            return
        }
        let work = Task {
            repeat {
                needsAnother = false
                await pass()
            } while needsAnother
            running = nil
        }
        running = work
        await work.value
    }

    private func pass() async {
        let next = await index.list(open: model?.editor?.board)
        // Something may have been locked meanwhile, and then this is not to be shown even for a moment.
        if needsAnother { return }
        if today != clock.today { today = clock.today }
        if next != list { list = next }
        let open = Set(next.toDos.map(\.id)).subtracting(ticking)
        if ticked.contains(where: { open.contains($0.id) }) { ticked.removeAll { open.contains($0.id) } }
        await reminders.follow(next.toDos, clock: clock)
    }

    /// The list is opened afresh.
    func begin() { ticked = [] }

    /// Takes everything of a board that has been locked off the list at once.
    func forget(board: UUID) {
        list?.forget(board: board)
        ticked.removeAll { $0.id.board == board }
        if running != nil { needsAnother = true }
        Task {
            await index.forget(board)
            follow()
        }
    }

    // MARK: What is shown

    var parts: [Part] {
        let toDos = ticked + (list?.toDos ?? []).filter { toDo in !ticked.contains { $0.id == toDo.id } }
        let groups = Dictionary(grouping: toDos) { $0.part(today: today) }
        return ToDo.Part.allCases.compactMap { part in
            groups[part].map { Part(id: part, toDos: Self.sorted($0)) }
        }
    }

    /// By date, then by board, then as they are on the board, so that a line keeps its place when it is ticked.
    private static func sorted(_ toDos: [ToDo]) -> [ToDo] {
        toDos.sorted { a, b in
            if let one = a.due, let other = b.due, one != other { return one < other }
            if a.boardTitle != b.boardTitle {
                return a.boardTitle.localizedStandardCompare(b.boardTitle) == .orderedAscending
            }
            let (one, other) = (a.id, b.id)
            return (one.board, one.box.item, one.box.line) < (other.board, other.box.item, other.box.line)
        }
    }

    func isTicked(_ toDo: ToDo) -> Bool {
        !unticking.contains(toDo.id) && ticked.contains { $0.id == toDo.id }
    }

    /// Ticks a line here and on its board, or takes the tick away. Shown at once, because the board may take a moment
    /// to be read and saved.
    func toggle(_ toDo: ToDo) async {
        guard let model, !ticking.contains(toDo.id), !unticking.contains(toDo.id) else { return }
        if isTicked(toDo) {
            unticking.insert(toDo.id)
            if await model.setTicked(false, toDo) { await update() }
            unticking.remove(toDo.id)
        } else {
            ticking.insert(toDo.id)
            ticked.append(toDo)
            if await model.setTicked(true, toDo) {
                await update()
            } else {
                ticked.removeAll { $0.id == toDo.id }
            }
            ticking.remove(toDo.id)
        }
    }
}
