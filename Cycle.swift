import Foundation

struct CycleLengths {
    static let workMinuteRange = 1...180
    static let restMinuteRange = 1...60

    let work: TimeInterval
    let rest: TimeInterval

    static func clampMinutes(_ value: Int, to range: ClosedRange<Int>) -> Int {
        return min(range.upperBound, max(range.lowerBound, value))
    }
}

struct RestPeriod: Equatable {
    let start: Date
    let end: Date

    func remainingFraction(at now: Date) -> Double {
        let duration = max(1, end.timeIntervalSince(start))
        return min(1, max(0, end.timeIntervalSince(now) / duration))
    }
}

enum Phase: Equatable {
    case work(until: Date)
    case paused(remaining: TimeInterval)
    case rest(RestPeriod)

    var isResting: Bool {
        if case .rest = self { return true }
        return false
    }

    func remaining(at now: Date) -> TimeInterval {
        switch self {
        case .work(let end): return max(0, end.timeIntervalSince(now))
        case .paused(let remaining): return max(1, remaining)
        case .rest(let period): return max(0, period.end.timeIntervalSince(now))
        }
    }

    // Resolve missed ticks while awake against the original deadline.
    func advanced(to now: Date, lengths: CycleLengths) -> Phase {
        let workEnd: Date
        switch self {
        case .paused:
            return self
        case .work(let end):
            workEnd = end
        case .rest(let period):
            workEnd = period.end.addingTimeInterval(lengths.work)
            if now < period.end { return self }
        }
        let elapsed = now.timeIntervalSince(workEnd)
        if elapsed < 0 { return .work(until: workEnd) }

        let cycle = lengths.rest + lengths.work
        guard cycle.isFinite, cycle > 0 else { return .paused(remaining: 1) }
        let offset = elapsed.truncatingRemainder(dividingBy: cycle)
        let restStart = now.addingTimeInterval(-offset)
        let restEnd = restStart.addingTimeInterval(lengths.rest)
        if offset < lengths.rest { return .rest(RestPeriod(start: restStart, end: restEnd)) }
        return .work(until: restStart.addingTimeInterval(cycle))
    }

    func afterSleep(from sleepStart: Date?, to wake: Date, lengths: CycleLengths) -> Phase {
        let freshWork = Phase.work(until: wake.addingTimeInterval(max(1, lengths.work)))
        guard let sleepStart = sleepStart else {
            // Without a sleep timestamp there is no safe deadline to resume.
            if case .paused = self { return self }
            return freshWork
        }
        let slept = max(0, wake.timeIntervalSince(sleepStart))
        guard slept < max(1, lengths.rest) else { return freshWork }

        switch self {
        case .work(let end):
            let remaining = max(1, end.timeIntervalSince(sleepStart))
            return .work(until: wake.addingTimeInterval(remaining))
        case .paused:
            return self
        case .rest(let period):
            guard wake < period.end else { return freshWork }
            return .rest(RestPeriod(start: period.start.addingTimeInterval(slept),
                                    end: period.end.addingTimeInterval(slept)))
        }
    }
}

struct EscapeHold {
    private static let hintDelay: TimeInterval = 2
    private static let exitDelay: TimeInterval = 10
    // Allow a 1.5-second stall plus one heartbeat (including its timer tolerance).
    private static let maximumSampleGap: TimeInterval = 1.6
    private var started: TimeInterval?
    private var lastSample: TimeInterval?
    private var needsRelease = true
    private(set) var hintProgress: Double?

    mutating func keyPressed(at uptime: TimeInterval) {
        // A non-repeat key-down proves this is a new press, even if polling missed
        // the preceding release.
        started = nil
        hintProgress = nil
        _ = update(isDown: true, at: uptime)
    }

    mutating func update(isDown: Bool, at uptime: TimeInterval) -> Bool {
        if let last = lastSample, uptime - last > Self.maximumSampleGap {
            started = nil
            needsRelease = true
        }
        lastSample = uptime
        hintProgress = nil
        if !isDown {
            started = nil
            needsRelease = false
            return false
        }
        if needsRelease { return false }
        let start = started ?? uptime
        started = start
        let elapsed = uptime - start
        if elapsed >= Self.hintDelay {
            hintProgress = min(1, (elapsed - Self.hintDelay) / max(1, Self.exitDelay - Self.hintDelay))
        }
        return elapsed >= Self.exitDelay
    }
}
