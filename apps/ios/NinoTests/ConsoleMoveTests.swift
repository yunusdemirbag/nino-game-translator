// SPDX-License-Identifier: AGPL-3.0-only
// Copyright (C) 2026 Nino contributors

import NinoRemotePlay
import XCTest
@testable import Nino

/// PS5'in adresi değişince yeni adresin seçilmesi ve kopma nedeninin düzeltilmesi.
final class ConsoleMoveTests: XCTestCase {
    private func console(_ name: String, _ address: String, ps5: Bool = true) -> ConsoleInfo {
        ConsoleInfo(name: name, address: address, isPS5: ps5)
    }

    func testPicksTheSavedNameAtItsNewAddress() {
        let found = [console("Salon", "192.168.1.115"), console("Oda", "192.168.1.20")]
        XCTAssertEqual(ConsoleMove.pick(found, name: "Salon", isPS5: true)?.address, "192.168.1.115")
    }

    func testFallsBackToTheOnlyConsoleOfTheSameType() {
        let found = [console("Yeni ad", "192.168.1.115"), console("Salon", "192.168.1.30", ps5: false)]
        XCTAssertEqual(ConsoleMove.pick(found, name: "Salon", isPS5: true)?.address, "192.168.1.115")
    }

    func testDoesNotGuessWhenAmbiguous() {
        XCTAssertNil(ConsoleMove.pick([], name: "Salon", isPS5: true))
        XCTAssertNil(ConsoleMove.pick([console("A", "1.1.1.1"), console("B", "1.1.1.2")], name: "Salon", isPS5: true))
        XCTAssertNil(ConsoleMove.pick([console("Salon", "1.1.1.1"), console("Salon", "1.1.1.2")], name: "Salon", isPS5: true))
        XCTAssertNil(ConsoleMove.pick([console("Salon", "1.1.1.1", ps5: false)], name: "Salon", isPS5: true))
    }

    func testSearchIsRateLimited() {
        let now = Date()
        XCTAssertTrue(ConsoleMove.maySearch(last: nil, now: now))
        XCTAssertFalse(ConsoleMove.maySearch(last: now.addingTimeInterval(-10), now: now))
        XCTAssertTrue(ConsoleMove.maySearch(last: now.addingTimeInterval(-31), now: now))
    }

    func testNotFoundOnlyWhenTheConsoleIsSilent() {
        XCTAssertEqual(ConsoleMove.refine(.notFound("h"), answer: nil), .notFound("h"))
        XCTAssertEqual(ConsoleMove.refine(.notFound("h"), answer: .standby), .asleep)
        XCTAssertEqual(ConsoleMove.refine(.notFound("h"), answer: .ready), .network)
        XCTAssertEqual(ConsoleMove.refine(.inUse, answer: .ready), .inUse)
    }

    /// Yeni adres kalıcı yazılır; bu arada başka bir konsol eşlendiyse ona dokunulmaz.
    @MainActor
    func testNewAddressIsSavedOnlyForTheSameConsole() {
        let saved = PairedConsole(host: "192.168.1.105", name: "Salon", registKey: Data(repeating: 1, count: 16),
                                  morning: Data(repeating: 2, count: 16))
        let store = MemoryStore()
        store.save(saved, for: Keys.console)
        let temp = FileManager.default.temporaryDirectory
        let model = AppModel(store: store, defaults: UserDefaults(suiteName: "nino-move-\(UUID())")!,
                             folders: AppFolders(support: temp, logs: temp), ephemeral: true)
        var other = saved
        other.registKey = Data(repeating: 9, count: 16)
        model.saveConsoleHost("192.168.1.50", for: other)
        XCTAssertEqual(model.console?.host, "192.168.1.105")
        model.saveConsoleHost("192.168.1.115", for: saved)
        XCTAssertEqual(model.console?.host, "192.168.1.115")
        XCTAssertEqual(store.load(PairedConsole.self, for: Keys.console)?.host, "192.168.1.115")
    }
}
