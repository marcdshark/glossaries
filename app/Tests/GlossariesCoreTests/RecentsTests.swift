import Testing
@testable import GlossariesCore

@Suite struct TheRecentRow {
    private func recents(_ ids: String..., most: Int = 3) -> Recents {
        var recents = Recents()
        for id in ids { recents.use(id, most: most) }
        return recents
    }

    @Test func startsEmpty() {
        #expect(Recents().row.isEmpty)
        #expect(Recents().last == nil)
    }

    @Test func aNewOneComesFirst() {
        #expect(recents("a", "b", "c").row == ["c", "b", "a"])
        #expect(recents("a", "b", "c").last == "c")
    }

    @Test func oneThatIsAlreadyThereKeepsItsPlace() {
        let recents = recents("a", "b", "c", "a", "b")
        #expect(recents.row == ["c", "b", "a"])
        #expect(recents.last == "b")
    }

    @Test func aFullRowLosesTheOneYouDidNotUseTheLongest() {
        #expect(recents("a", "b", "c", "a", "d").row == ["d", "c", "a"])
    }

    /// Your agent made one while you read another.
    @Test func oneYouDidNotOpenYetComesFirstToo() {
        var recents = recents("a", "b", "c")
        recents.add("d", most: 3)
        #expect(recents.row == ["d", "c", "b"])
        #expect(recents.last == "c")
        recents.add("b", most: 3)
        #expect(recents.row == ["d", "c", "b"])
        var first = Recents()
        first.add("a", most: 3)
        #expect(first.row == ["a"])
    }

    @Test func aShorterRowThanBeforeKeepsTheLastUsed() {
        var recents = recents("a", "b", "c", "d", most: 4)
        recents.use("b", most: 2)
        #expect(recents.row == ["d", "b"])
    }

    @Test func comesBackAfterARestart() {
        let old = recents("a", "b", "c", "a")
        #expect(Recents(row: old.row, used: old.used) == old)
    }

    @Test func savedPartsThatDoNotMatchAreLeftOut() {
        let recents = Recents(row: ["a", "b"], used: ["b", "c"])
        #expect(recents.row == ["b"])
        #expect(recents.last == "b")
    }
}

@Suite struct NextAndPrevious {
    private let row = ["a", "b", "c"]

    @Test func movesAlongTheRow() {
        #expect(Page.glossary("a").moved(by: 1, in: row) == .glossary("b"))
        #expect(Page.glossary("c").moved(by: -1, in: row) == .glossary("b"))
    }

    @Test func theFullListComesBeforeTheFirst() {
        #expect(Page.glossary("a").moved(by: -1, in: row) == .list)
        #expect(Page.list.moved(by: 1, in: row) == .glossary("a"))
    }

    @Test func stopsAtBothEnds() {
        #expect(Page.glossary("c").moved(by: 1, in: row) == nil)
        #expect(Page.list.moved(by: -1, in: row) == nil)
        #expect(Page.list.moved(by: 1, in: []) == nil)
    }

    /// Its file was deleted while it was open.
    @Test func oneThatIsGoneCountsAsTheFullList() {
        #expect(Page.glossary("x").moved(by: 1, in: row) == .glossary("a"))
        #expect(Page.glossary("x").moved(by: -1, in: row) == nil)
    }
}
