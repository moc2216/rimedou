import XCTest
@testable import RimeDouCore

final class ProviderTests: XCTestCase {
    func testAllProviderCombinationsWithAndWithoutSquirrel() throws {
        for mask in 0..<16 {
            var sources: Set<String> = ["com.apple.keylayout.ABC"]
            var expected: Set<VoiceProviderID> = []
            if mask & 1 != 0 { sources.insert(VoiceProviderRegistry.doubaoInputSourceIdentifier); expected.insert(.doubao) }
            if mask & 2 != 0 { sources.insert(VoiceProviderRegistry.qianwenInputSourceIdentifier); expected.insert(.qianwen) }
            if mask & 4 != 0 { expected.insert(.chatterfly) }
            if mask & 8 != 0 { sources.insert("im.rime.inputmethod.Squirrel.Hans") }
            let found = VoiceProviderRegistry.installedProviders(chatterflyInstalled: mask & 4 != 0, hasInputSource: sources.contains)
            XCTAssertEqual(found, expected)
            let config = try RimeDouConfig.load(from: Data(#"{"qianwen_VoiceHotkey":"LeftShift+LeftControl","chatterfly_VoiceHotkey":"LeftCommand+LeftOption+B"}"#.utf8), installedProviders: found)
            for saved in VoiceProviderID.allCases {
                XCTAssertEqual(VoiceProviderRegistry.availableDefinition(for: saved, installed: found, config: config)?.id,
                               expected.contains(saved) ? saved : nil)
            }
            XCTAssertEqual(VoiceProviderSelectionResolver.initial(saved: nil, installed: found, config: config),
                           VoiceProviderID.allCases.first(where: expected.contains))
        }
    }

    func testUnconfiguredProviderDoesNotBlockFirstUseOrReplaceSavedChoice() throws {
        let config = try RimeDouConfig.load(from: Data(#"{"chatterfly_VoiceHotkey":"LeftCommand+LeftOption+B"}"#.utf8))
        let installed: Set<VoiceProviderID> = [.qianwen, .chatterfly]
        XCTAssertEqual(VoiceProviderSelectionResolver.initial(saved: nil, installed: installed, config: config), .chatterfly)
        XCTAssertEqual(VoiceProviderSelectionResolver.initial(saved: .doubao, installed: installed, config: config), .doubao)
        XCTAssertNil(VoiceProviderRegistry.availableDefinition(for: .doubao, installed: installed, config: config))
        XCTAssertNil(VoiceProviderRegistry.availableDefinition(for: .qianwen, installed: installed, config: config))
        XCTAssertEqual(VoiceProviderSelectionResolver.initial(saved: nil, installed: [.qianwen], config: config), .qianwen)
    }

    func testUnusedProviderSettingsCannotInvalidateAnInstalledProvider() throws {
        let data = Data(#"{"doubao_VoiceHotkey":false,"chatterfly_VoiceHotkey":[],"qianwen_VoiceHotkey":"LeftShift+LeftControl","triggerHotkey":"RightOption"}"#.utf8)
        let config = try RimeDouConfig.load(from: data, installedProviders: [.qianwen])
        XCTAssertEqual(config.triggerHotkey, Hotkey.parse("RightOption"))
        XCTAssertEqual(config.qianwenVoiceHotkey, Hotkey.parse("LeftShift+LeftControl"))
    }

    func testInstalledProviderDetectionHandlesIndependentAndLegacySources() {
        let d = VoiceProviderRegistry.doubaoInputSourceIdentifier
        let q = VoiceProviderRegistry.qianwenInputSourceIdentifier
        let legacy = VoiceProviderRegistry.qianwenLegacyInputSourceIdentifier
        let cases: [(Set<String>, Set<VoiceProviderID>)] = [
            ([], []), ([d], [.doubao]), ([q], [.qianwen]), ([legacy], [.qianwen]),
            ([d, q], [.doubao, .qianwen]), ([d, legacy], [.doubao, .qianwen]),
            ([VoiceProviderRegistry.qianwenServiceBundleIdentifier, "im.rime.inputmethod.Squirrel.Hans"], [])
        ]
        for (sources, expected) in cases {
            XCTAssertEqual(VoiceProviderRegistry.installedProviders { sources.contains($0) }, expected)
        }
        XCTAssertEqual(VoiceProviderRegistry.installedProviders(chatterflyInstalled: true) { _ in false }, [.chatterfly])
        XCTAssertEqual(VoiceProviderRegistry.installedProviders { $0 == VoiceProviderRegistry.chatterflyInputSourceIdentifier }, [.chatterfly])
        XCTAssertFalse(VoiceProviderRegistry.isVoiceInputSourceIdentifier(VoiceProviderRegistry.chatterflyInputSourceIdentifier))
    }

    func testAvailabilityAndSavedSelectionNeverFailOver() {
        XCTAssertNil(VoiceProviderSelectionResolver.resolve(saved: nil, usableProviders: []))
        XCTAssertEqual(VoiceProviderSelectionResolver.resolve(saved: nil, usableProviders: [.doubao]), .doubao)
        XCTAssertEqual(VoiceProviderSelectionResolver.resolve(saved: nil, usableProviders: [.qianwen]), .qianwen)
        XCTAssertEqual(VoiceProviderSelectionResolver.resolve(saved: nil, usableProviders: [.chatterfly]), .chatterfly)
        XCTAssertEqual(VoiceProviderSelectionResolver.resolve(saved: nil, usableProviders: [.doubao, .qianwen]), .doubao)
        XCTAssertEqual(VoiceProviderSelectionResolver.resolve(saved: .qianwen, usableProviders: [.doubao]), .qianwen)
    }

    func testLegacyConfigLeavesQianwenUnconfigured() throws {
        let config = try RimeDouConfig.load(from: Data(#"{"voiceHotkey":"RightControl"}"#.utf8))
        XCTAssertNil(config.qianwenVoiceHotkey)
        XCTAssertNil(VoiceProviderRegistry.definition(for: .qianwen, config: config))
        XCTAssertEqual(VoiceProviderRegistry.definition(for: .doubao, config: config)?.restorePolicy, .immediate)
        XCTAssertEqual(try RimeDouConfig.load(from: JSONEncoder().encode(config)), config)
    }

    func testSessionFreezesProviderAndConfig() throws {
        var config = try RimeDouConfig.load(from: Data(#"{"qianwenVoiceHotkey":"RightOption"}"#.utf8))
        let provider = try XCTUnwrap(VoiceProviderRegistry.definition(for: .qianwen, config: config))
        let session = VoiceSessionSnapshot(provider: provider, config: config, restoreInputSourceIdentifier: "im.rime.inputmethod.Squirrel.Hans")
        config.qianwenVoiceHotkey = Hotkey(keys: [.leftShift])
        config.qianwenCompletionTimeout = 20
        XCTAssertEqual(session.provider.transportHotkey, Hotkey(keys: [.rightOption]))
        XCTAssertEqual(session.config.qianwenCompletionTimeout, 60)
        XCTAssertEqual(session.provider.restorePolicy, .waitForProviderWindow)
    }

    func testQianwenConflictsDisableOnlyQianwen() throws {
        for key in ["RightCommand", "RightControl", "Control", "RightControl+Space", "RightCommand+Space", "Space+Tab", "NotAKey"] {
            var warnings: [String] = []
            let data = try JSONSerialization.data(withJSONObject: ["qianwenVoiceHotkey": key])
            let config = try RimeDouConfig.load(from: data, onWarning: { warnings.append($0) })
            XCTAssertNil(config.qianwenVoiceHotkey, key)
            XCTAssertEqual(config.voiceHotkey, RimeDouConfig.default.voiceHotkey)
            XCTAssertEqual(config.triggerHotkey, RimeDouConfig.default.triggerHotkey)
            XCTAssertFalse(warnings.isEmpty, key)
        }
    }

    func testQianwenConflictWithSecondTriggerKeepsMouseTrigger() throws {
        let config = try RimeDouConfig.load(from: Data(#"{"triggerHotkey2":"Control+Option+Command+Z","qianwenVoiceHotkey":"Control+Option+Command+Z"}"#.utf8))
        XCTAssertNotNil(config.triggerHotkey2)
        XCTAssertNil(config.qianwenVoiceHotkey)
    }

    func testQianwenTimingAndValidConfigRoundTrip() throws {
        let config = try RimeDouConfig.load(from: Data(#"{"qianwenVoiceHotkey":"RightOption","qianwenCompletionTimeout":0,"qianwenGoneStabilityDelay":0}"#.utf8))
        XCTAssertEqual(config.qianwenVoiceHotkey, Hotkey(keys: [.rightOption]))
        XCTAssertEqual(config.qianwenCompletionTimeout, 60)
        XCTAssertEqual(config.qianwenGoneStabilityDelay, 0.15)
        XCTAssertEqual(try RimeDouConfig.load(from: JSONEncoder().encode(config)), config)
    }

    func testChatterflyConfigRoundTripsAndConflictsKeepExistingProviders() throws {
        let config = try RimeDouConfig.load(from: Data(#"{"chatterfly_VoiceHotkey":"LeftCommand+LeftOption+B"}"#.utf8))
        XCTAssertEqual(config.chatterflyVoiceHotkey, Hotkey.parse("LeftCommand+LeftOption+B"))
        XCTAssertEqual(try RimeDouConfig.load(from: JSONEncoder().encode(config)), config)
        XCTAssertNil(RimeDouConfig.default.chatterflyVoiceHotkey)

        let conflict = Data(#"{"qianwen_VoiceHotkey":"LeftShift+LeftControl","chatterfly_VoiceHotkey":"LeftControl+B"}"#.utf8)
        let all = try RimeDouConfig.load(from: conflict)
        XCTAssertNotNil(all.qianwenVoiceHotkey)
        XCTAssertNil(all.chatterflyVoiceHotkey)
        XCTAssertNotNil(try RimeDouConfig.load(from: conflict, installedProviders: [.chatterfly]).chatterflyVoiceHotkey)

        let invalid = try RimeDouConfig.load(from: Data(#"{"triggerHotkey2":"LeftOption+Z","chatterfly_VoiceHotkey":"LeftControl+Z"}"#.utf8))
        XCTAssertNotNil(invalid.triggerHotkey2)
        XCTAssertNil(invalid.chatterflyVoiceHotkey)
    }

    func testRuntimeProviderIdentityRequiresExactIdentifier() {
        XCTAssertEqual(VoiceProviderRegistry.provider(forInputSourceIdentifier: "com.qianwen.inputmethod.desktopime.hans"), .qianwen)
        XCTAssertEqual(VoiceProviderRegistry.provider(forInputSourceIdentifier: "com.qianwen.inputmethod.desktopime.pinyin"), .qianwen)
        for value in ["千问", "doubao", "com.qianwen.inputmethod.desktopime.hans.other", ""] {
            XCTAssertNil(VoiceProviderRegistry.provider(forInputSourceIdentifier: value))
        }
    }
}
