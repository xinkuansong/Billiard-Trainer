import AVFoundation
import XCTest
@testable import CuePhys

@MainActor
final class TrainingMusicTests: XCTestCase {
    func testLateActivationCannotPlayAfterDepartureOrBackground() async {
        for background in [false, true] {
            let output = MockTrainingMusicPlayback()
            let started = expectation(description: "activation started")
            let finished = expectation(description: "activation returned")
            var resume: CheckedContinuation<Void, Never>?
            let music = TrainingMusicPlayer(enabled: true, applicationActive: true,
                makePlayer: { output }, activateSession: {
                    await withCheckedContinuation { continuation in
                        resume = continuation
                        started.fulfill()
                    }
                    finished.fulfill()
                })
            let owner = UUID()
            music.enter(owner)
            music.enter(owner) // A second subscriber must share the pending activation.
            await fulfillment(of: [started], timeout: 2)
            if background { music.setApplicationActive(false) } else { music.leave(owner) }
            resume?.resume()
            await fulfillment(of: [finished], timeout: 2)
            // Let the activation's actor continuation finish before observing its output.
            await Task.yield()
            XCTAssertEqual(output.starts, 0)
            XCTAssertFalse(music.isPlaying)
        }
    }

    func testAudioSessionWorkRunsOffMainAndRecoversAfterFailure() async throws {
        enum Expected: Error { case failure }
        do {
            try await AmbientAudioSession.perform {
                XCTAssertFalse(Thread.isMainThread)
                throw Expected.failure
            }
            XCTFail("Worker must propagate the error")
        } catch Expected.failure {} catch { XCTFail("Unexpected error: \(error)") }
        try await AmbientAudioSession.perform { XCTAssertFalse(Thread.isMainThread) }
    }

    func testPreferencesDefaultIndependentlyAndPersistExplicitChoices() throws {
        let suite = "TrainingMusicTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        XCTAssertFalse(prefs.backgroundMusicEnabled)
        XCTAssertFalse(prefs.soundEffectsEnabled)
        prefs.backgroundMusicEnabled = false
        prefs.soundEffectsEnabled = true
        let restored = UserPreferences(defaults: defaults)
        XCTAssertFalse(restored.backgroundMusicEnabled)
        XCTAssertTrue(restored.soundEffectsEnabled)
        restored.backgroundMusicEnabled = true
        XCTAssertTrue(UserPreferences(defaults: defaults).backgroundMusicEnabled)
        XCTAssertTrue(UserPreferences(defaults: defaults).soundEffectsEnabled)
    }

    func testUpgradingPreservesEitherSavedShotPreference() throws {
        let suite = "TrainingMusicTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for saved in [false, true] {
            defaults.set(saved, forKey: "soundEffectsEnabled")
            let prefs = UserPreferences(defaults: defaults)
            XCTAssertFalse(prefs.backgroundMusicEnabled)
            XCTAssertEqual(prefs.soundEffectsEnabled, saved)
        }
    }

    func testVisiblePagesShareOnePlayerAndLastDeparturePauses() async {
        let output = MockTrainingMusicPlayback()
        var creations = 0
        let music = TrainingMusicPlayer(enabled: true, applicationActive: true,
            makePlayer: { creations += 1; return output }, activateSession: {})
        let first = UUID(), second = UUID()
        XCTAssertFalse(music.isPlaying)
        music.enter(first)
        await music.waitForPendingActivation()
        music.enter(first)
        await music.waitForPendingActivation()
        music.enter(second)
        await music.waitForPendingActivation()
        XCTAssertEqual(output.starts, 1)
        XCTAssertEqual(creations, 1)
        music.leave(first)
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
        music.leave(second)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.enter(first)
        await music.waitForPendingActivation()
        XCTAssertEqual(creations, 1, "Resume the existing loop instead of restarting the track")
        XCTAssertEqual(output.starts, 2)
    }

    func testBackgroundRestAndSettingCannotStartHiddenPage() async {
        let output = MockTrainingMusicPlayback()
        let music = TrainingMusicPlayer(enabled: false, applicationActive: true,
            makePlayer: { output }, activateSession: {})
        let owner = UUID()
        music.enter(owner)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.setEnabled(true)
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
        music.setApplicationActive(false)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.setEnabled(false)
        await music.waitForPendingActivation()
        music.setEnabled(true)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.setApplicationActive(true)
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
        music.setResting(true)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.leave(owner)
        await music.waitForPendingActivation()
        music.setResting(false)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.setApplicationActive(false)
        await music.waitForPendingActivation()
        music.setApplicationActive(true)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
    }

    func testInterruptionRespectsResumeFlagAndPreference() async {
        let output = MockTrainingMusicPlayback()
        let music = TrainingMusicPlayer(enabled: true, applicationActive: true,
            makePlayer: { output }, activateSession: {})
        music.enter(UUID())
        await music.waitForPendingActivation()
        music.beginInterruption()
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.endInterruption(shouldResume: false)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        music.endInterruption(shouldResume: true)
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
        music.beginInterruption()
        await music.waitForPendingActivation()
        music.setEnabled(false)
        await music.waitForPendingActivation()
        music.endInterruption(shouldResume: true)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
    }

    func testFailedActivationCanRecoverOnNextEntry() async {
        let output = MockTrainingMusicPlayback()
        var fail = true
        let music = TrainingMusicPlayer(enabled: true, applicationActive: true,
            makePlayer: { output }, activateSession: {
                if fail { throw NSError(domain: "AudioTest", code: 1) }
            })
        let owner = UUID()
        music.enter(owner)
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        fail = false
        music.leave(owner)
        await music.waitForPendingActivation()
        music.enter(owner)
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
    }

    func testBundledLoopDecodesToExactlySixtySeconds() async throws {
        let url = try XCTUnwrap(TrainingMusicPlayer.resourceURL())
        let file = try AVAudioFile(forReading: url)
        XCTAssertEqual(file.processingFormat.channelCount, 2)
        XCTAssertEqual(file.processingFormat.sampleRate, 44_100)
        XCTAssertEqual(file.length, 2_646_000)
        let audio = try AVAudioPlayer(contentsOf: url)
        XCTAssertEqual(audio.duration, 60, accuracy: 0.001)
        audio.numberOfLoops = -1
        XCTAssertTrue(audio.prepareToPlay())
        try await AmbientAudioSession.activate()
        defer { audio.stop() }
        XCTAssertTrue(audio.play())
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertGreaterThan(audio.currentTime, 0)
        audio.pause()
        XCTAssertFalse(audio.isPlaying)
        let pausedAt = audio.currentTime
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(audio.currentTime, pausedAt, accuracy: 0.001)
    }

    func testMediaServicesResetRecreatesPlayerOnlyWhenNeeded() async {
        var creations = 0
        let music = TrainingMusicPlayer(enabled: true, applicationActive: true,
            makePlayer: { creations += 1; return MockTrainingMusicPlayback() }, activateSession: {})
        let owner = UUID()
        music.enter(owner)
        await music.waitForPendingActivation()
        music.resetMediaServices()
        await music.waitForPendingActivation()
        XCTAssertTrue(music.isPlaying)
        XCTAssertEqual(creations, 2)
        music.leave(owner)
        await music.waitForPendingActivation()
        music.resetMediaServices()
        await music.waitForPendingActivation()
        XCTAssertFalse(music.isPlaying)
        XCTAssertEqual(creations, 2)
    }
}
