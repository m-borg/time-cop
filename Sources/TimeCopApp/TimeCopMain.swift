import SwiftUI
import TimeCopCore

@main
struct TimeCopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var controller = TimeCopController()

    var body: some Scene {
        MenuBarExtra {
            PopoverRootView(store: controller.store, isFloatingWindow: false)
                .onAppear {
                    controller.surfaceDidAppear()
                }
                .onDisappear {
                    controller.surfaceDidDisappear()
                }
        } label: {
            MenuBarLabelView(state: controller.menuBarState)
        }
        .menuBarExtraStyle(.window)

        Window("Time Cop", id: "floating-timer") {
            PopoverRootView(store: controller.store, isFloatingWindow: true)
                .onAppear {
                    controller.store.isPinned = true
                    controller.surfaceDidAppear()
                }
                .onDisappear {
                    controller.store.isPinned = false
                    controller.surfaceDidDisappear()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .windowLevel(.floating)
        .windowBackgroundDragBehavior(.enabled)
    }
}
