import Foundation

@MainActor
final class Presenter {
    let glossary: Glossary
    let panel = GlossPanel()
    private(set) var snapshot: Snapshot?
    private(set) var line: GlossLine?
    private var pending: Task<Void, Never>?
    private(set) var revision = 0
    var useModel = true

    init(glossary: Glossary) {
        self.glossary = glossary
    }

    func update(_ next: Snapshot?) {
        guard next != snapshot else { return }
        let old = snapshot
        snapshot = next
        if let next, old?.row == next.row, let line {
            panel.show(line, at: next.frame)
            return
        }
        revision += 1
        pending?.cancel()
        pending = nil
        guard let next else {
            line = nil
            panel.hide()
            return
        }
        let initial = GlossLine(row: next.row, glossary: glossary)
        line = initial
        panel.show(initial, at: next.frame)
        guard useModel else { return }
        let unknown = initial.unknown
        guard !unknown.isEmpty else { return }
        let ticket = revision
        pending = Task.detached(priority: .utility) { [weak self] in
            // Only defer model work during rapid typing. Dictionary hits are already on the panel.
            try? await Task.sleep(for: .milliseconds(55))
            guard !Task.isCancelled, let self else { return }
            try? await LocalTranslation.stream(unknown) { word, english in
                await self.accept(word, english, ticket: ticket)
            }
        }
    }

    func accept(_ word: String, _ english: String, ticket: Int) {
        guard ticket == revision, let snapshot, var updated = line else { return }
        updated.fill(word, with: english)
        guard updated != line else { return }
        line = updated
        panel.show(updated, at: snapshot.frame)
    }
}
