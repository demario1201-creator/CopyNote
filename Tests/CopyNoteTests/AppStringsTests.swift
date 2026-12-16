import XCTest
@testable import CopyNote

final class AppStringsTests: XCTestCase {
    private var originalPreference: String = "system"

    override func setUp() {
        super.setUp()
        originalPreference = LanguageManager.shared.preference
    }

    override func tearDown() {
        LanguageManager.shared.preference = originalPreference
        super.tearDown()
    }

    func testLanguageSwitchingUpdatesStringsImmediately() {
        LanguageManager.shared.preference = "zh"
        XCTAssertEqual(AppStrings.Toolbar.newNote, "新建便签")
        XCTAssertEqual(AppStrings.Settings.title, "设置")
        XCTAssertEqual(NoteStore.SortOrder.updatedDesc.localizedName, "最近更新")
        XCTAssertEqual(NoteColorTheme.yellow.name, "柠檬黄")

        LanguageManager.shared.preference = "en"
        XCTAssertEqual(AppStrings.Toolbar.newNote, "New Note")
        XCTAssertEqual(AppStrings.Settings.title, "Settings")
        XCTAssertEqual(NoteStore.SortOrder.updatedDesc.localizedName, "Recent Updates")
        XCTAssertEqual(NoteColorTheme.yellow.name, "Lemon")

        LanguageManager.shared.preference = "zh"
        XCTAssertEqual(AppStrings.Toolbar.newNote, "新建便签")
    }
}
