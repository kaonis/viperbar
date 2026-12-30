import Testing
import ViperCore

@Test func secondClickClosesWithoutImmediateReopen() {
    var toggle = MenuToggle()
    #expect(toggle.click(at: 1) == .open)
    #expect(toggle.click(at: 2) == .close)
    toggle.dismissed(at: 2.01)
    #expect(toggle.click(at: 2.03) == .ignore)
    #expect(toggle.click(at: 2.3) == .open)
}

@Test func forwardedClickAfterOutsideDismissalIsConsumed() {
    var toggle = MenuToggle()
    #expect(toggle.click(at: 1) == .open)
    toggle.dismissed(at: 3)
    #expect(toggle.click(at: 3.04) == .ignore)
    #expect(toggle.click(at: 3.2) == .open)
}

@Test func closingByEscapeAllowsNextClick() {
    var toggle = MenuToggle()
    #expect(toggle.click(at: 0) == .open)
    toggle.dismissed(at: 0.3)
    #expect(toggle.click(at: 0.6) == .open)
}
