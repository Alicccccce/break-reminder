import AppKit

private var failures = 0

private func expectEqual<T: Equatable>(_ actual: T, _ expected: T, line: UInt = #line) {
    if actual != expected {
        failures += 1
        print("FAIL line \(line): expected \(expected), got \(actual)")
    }
}

private func expectFalse(_ value: Bool, line: UInt = #line) {
    expectEqual(value, false, line: line)
}

private func expectTrue(_ value: Bool, line: UInt = #line) {
    expectEqual(value, true, line: line)
}

private final class CycleTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let lengths = CycleLengths(work: 1_200, rest: 300)

    private func at(_ seconds: TimeInterval) -> Date {
        return start.addingTimeInterval(seconds)
    }

    func testNormalCycleBoundaries() {
        let work = Phase.work(until: at(1_200))
        let rest = Phase.rest(RestPeriod(start: at(1_200), end: at(1_500)))
        expectEqual(work.advanced(to: at(1_199), lengths: lengths), work)
        expectEqual(work.advanced(to: at(1_200), lengths: lengths), rest)
        expectEqual(rest.advanced(to: at(1_499), lengths: lengths), rest)
        expectEqual(rest.advanced(to: at(1_500), lengths: lengths), .work(until: at(2_700)))
        expectEqual(work.advanced(to: at(2_700), lengths: lengths),
                       .rest(RestPeriod(start: at(2_700), end: at(3_000))))
    }

    func testNonpositiveCycleDoesNotDivideByZero() {
        let work = Phase.work(until: start)
        expectEqual(work.advanced(to: start, lengths: CycleLengths(work: 0, rest: 0)),
                    .paused(remaining: 1))
    }

    func testLongSleepStartsFullWorkEvenAtAnOldBreakBoundary() {
        let work = Phase.work(until: at(1_200))
        expectEqual(work.afterSleep(from: at(900), to: at(1_200), lengths: lengths),
                    .work(until: at(2_400)))
        expectEqual(work.afterSleep(from: at(900), to: at(2_710), lengths: lengths),
                    .work(until: at(3_910)))
    }

    func testShortSleepPreservesWorkRemaining() {
        let work = Phase.work(until: at(1_200))
        expectEqual(work.afterSleep(from: at(1_150), to: at(1_250), lengths: lengths),
                    .work(until: at(1_300)))
    }

    func testWorkDueAtSleepDoesNotImmediatelyOpenABreakAtWake() {
        let work = Phase.work(until: at(1_200))
        let resumed = work.afterSleep(from: at(1_202), to: at(1_302), lengths: lengths)
        expectEqual(resumed, .work(until: at(1_303)))
        expectEqual(resumed.advanced(to: at(1_302), lengths: lengths), resumed)
    }

    func testBreakEndingDuringShortSleepStartsFullWork() {
        let rest = Phase.rest(RestPeriod(start: at(1_200), end: at(1_500)))
        expectEqual(rest.afterSleep(from: at(1_450), to: at(1_500), lengths: lengths),
                    .work(until: at(2_700)))
    }

    func testUnfinishedBreakPreservesItsCountdownDuringShortSleep() {
        let rest = Phase.rest(RestPeriod(start: at(1_200), end: at(1_500)))
        expectEqual(rest.afterSleep(from: at(1_300), to: at(1_350), lengths: lengths),
                    .rest(RestPeriod(start: at(1_250), end: at(1_550))))
    }

    func testShortSleepKeepsPauseAndMissingSleepStartAvoidsModulo() {
        let paused = Phase.paused(remaining: 15)
        expectEqual(paused.afterSleep(from: at(1_000), to: at(1_200), lengths: lengths), paused)
        expectEqual(paused.afterSleep(from: at(900), to: at(1_200), lengths: lengths),
                    .work(until: at(2_400)))
        expectEqual(Phase.work(until: at(1_200)).afterSleep(from: nil, to: at(1_200), lengths: lengths),
                    .work(until: at(2_400)))
    }

    func testCountdownFractionAndPauseHaveSafeBounds() {
        let zeroLength = RestPeriod(start: at(1_200), end: at(1_200))
        expectEqual(zeroLength.remainingFraction(at: at(1_200)), 0)
        expectEqual(zeroLength.remainingFraction(at: at(1_190)), 1)
        expectEqual(Phase.paused(remaining: 0).remaining(at: start), 1)
    }

    func testSettingsClampMinutesSeparately() {
        expectEqual(CycleLengths.clampMinutes(0, to: CycleLengths.workMinuteRange), 1)
        expectEqual(CycleLengths.clampMinutes(181, to: CycleLengths.workMinuteRange), 180)
        expectEqual(CycleLengths.clampMinutes(-1, to: CycleLengths.restMinuteRange), 1)
        expectEqual(CycleLengths.clampMinutes(61, to: CycleLengths.restMinuteRange), 60)
        expectEqual(CycleLengths.clampMinutes(25, to: CycleLengths.workMinuteRange), 25)
    }

    func testEscapeHoldSurvivesOneAndAHalfSecondSampleGap() {
        var hold = EscapeHold()
        expectFalse(hold.update(isDown: false, at: 0))
        expectFalse(hold.update(isDown: true, at: 1))
        for time in [2.5, 4, 5.5, 7, 8.5, 10, 10.99] {
            expectFalse(hold.update(isDown: true, at: time))
        }
        expectTrue(hold.update(isDown: true, at: 11))
    }

    func testEscapeHintStartsAtTwoSecondsAndDisappearsOnRelease() {
        var hold = EscapeHold()
        _ = hold.update(isDown: false, at: 0)
        _ = hold.update(isDown: true, at: 1)
        _ = hold.update(isDown: true, at: 2)
        _ = hold.update(isDown: true, at: 2.99)
        expectEqual(hold.hintProgress, nil)
        _ = hold.update(isDown: true, at: 3)
        expectEqual(hold.hintProgress, 0)
        for second in 4...7 { _ = hold.update(isDown: true, at: Double(second)) }
        expectEqual(hold.hintProgress, 0.5)
        _ = hold.update(isDown: false, at: 7.05)
        expectEqual(hold.hintProgress, nil)
    }

    func testEscapePreheldKeyAndOversizedGapRequireARelease() {
        var hold = EscapeHold()
        _ = hold.update(isDown: true, at: 0)
        _ = hold.update(isDown: true, at: 1.5)
        expectEqual(hold.hintProgress, nil)
        _ = hold.update(isDown: false, at: 1.75)
        _ = hold.update(isDown: true, at: 2)
        _ = hold.update(isDown: true, at: 3)
        _ = hold.update(isDown: true, at: 4)
        expectEqual(hold.hintProgress, 0)
        _ = hold.update(isDown: true, at: 5.75)
        expectEqual(hold.hintProgress, nil)
        for second in 6...17 { expectFalse(hold.update(isDown: true, at: Double(second))) }
    }

    func testFreshEscapePressDiscardsPreviousHold() {
        var hold = EscapeHold()
        _ = hold.update(isDown: false, at: 0)
        for second in 1...9 { _ = hold.update(isDown: true, at: Double(second)) }
        hold.keyPressed(at: 9.5)
        expectEqual(hold.hintProgress, nil)
        expectFalse(hold.update(isDown: true, at: 10.5))
    }

}

private func testThemePreferences() {
    let suite = "BreakReminder.ThemeTests.\(UUID().uuidString)"
    guard let defaults = UserDefaults(suiteName: suite) else {
        expectTrue(false)
        return
    }
    defer { defaults.removePersistentDomain(forName: suite) }

    expectEqual(BreakTheme.saved(in: defaults), .sage)
    expectEqual(defaults.string(forKey: "theme"), nil)
    for theme in BreakTheme.allCases {
        theme.save(in: defaults)
        expectEqual(defaults.string(forKey: "theme"), theme.rawValue)
        expectEqual(UserDefaults(suiteName: suite).map { BreakTheme.saved(in: $0) }, theme)
    }
    defaults.set("unknown", forKey: "theme")
    expectEqual(BreakTheme.saved(in: defaults), .sage)
}

private func testThemePalettes() {
    guard let light = NSAppearance(named: .aqua), let dark = NSAppearance(named: .darkAqua) else {
        expectTrue(false)
        return
    }
    let palettes = [light, dark].flatMap { appearance in
        BreakTheme.allCases.map { Palette.resolve(theme: $0, appearance: appearance) }
    }
    expectEqual(palettes.count, 6)
    expectTrue(palettes.allSatisfy { (2...3).contains($0.stops.count) })
    expectEqual(Set(palettes.compactMap { $0.stops.first }).count, 6)
    for tint in [\Palette.ink, \Palette.ring, \Palette.backdrop, \Palette.displayWash] {
        expectEqual(Set(palettes.map { $0[keyPath: tint] }).count, 6)
    }
}

private let tests = CycleTests()
let allTests = [
    tests.testNormalCycleBoundaries,
    tests.testNonpositiveCycleDoesNotDivideByZero,
    tests.testLongSleepStartsFullWorkEvenAtAnOldBreakBoundary,
    tests.testShortSleepPreservesWorkRemaining,
    tests.testWorkDueAtSleepDoesNotImmediatelyOpenABreakAtWake,
    tests.testBreakEndingDuringShortSleepStartsFullWork,
    tests.testUnfinishedBreakPreservesItsCountdownDuringShortSleep,
    tests.testShortSleepKeepsPauseAndMissingSleepStartAvoidsModulo,
    tests.testCountdownFractionAndPauseHaveSafeBounds,
    tests.testSettingsClampMinutesSeparately,
    tests.testEscapeHoldSurvivesOneAndAHalfSecondSampleGap,
    tests.testEscapeHintStartsAtTwoSecondsAndDisappearsOnRelease,
    tests.testEscapePreheldKeyAndOversizedGapRequireARelease,
    tests.testFreshEscapePressDiscardsPreviousHold,
    testThemePreferences,
    testThemePalettes
]
allTests.forEach { $0() }
print("Ran \(allTests.count) tests with \(failures) assertion failures.")
exit(failures == 0 ? 0 : 1)
