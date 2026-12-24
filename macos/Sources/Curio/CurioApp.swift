import AppKit
import CurioKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
  weak var studio: Studio?

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

  /// Closing the window quits, so it must not silently end a long task.
  @MainActor func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let activity = studio?.activity, !activity.isFinished else { return .terminateNow }
    let alert = NSAlert()
    alert.messageText = "Quit while Curio is still working?"
    alert.informativeText =
      "\(activity.kind.title) has not finished. "
      + (activity.kind.keepsProgressWhenStopped
        ? "What is done so far is kept." : "It will have to be started again.")
    alert.addButton(withTitle: "Keep Working")
    alert.addButton(withTitle: "Quit")
    return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
  }
}

/// Entry point: the app, or its self-test when asked for on the command line.
@main enum Launcher {
  @MainActor static func main() async {
    guard CommandLine.arguments.contains(SelfTest.flag) else {
      CurioApp.main()
      return
    }
    exit(
      await SelfTest.run(
        installation: AppEnvironment.installation, bundledModels: AppEnvironment.bundledModels,
        shaders: AppEnvironment.shaders))
  }
}

/// How this copy of the app is set up, read once from its bundle and environment.
enum AppEnvironment {
  static let environment = ProcessInfo.processInfo.environment

  static func info(_ key: String) -> String? {
    Bundle.main.object(forInfoDictionaryKey: key) as? String
  }

  static var installation: Installation {
    Installation.resolve(
      environment: environment, linkedProjectRoot: info("CurioProjectRoot"),
      bundle: Bundle.main.bundleURL,
      applicationSupport: FileManager.default.urls(
        for: .applicationSupportDirectory, in: .userDomainMask
      ).first ?? FileManager.default.homeDirectoryForCurrentUser,
      currentDirectory: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
  }

  /// MLX's compiled Metal shaders: inside the app, or in a source checkout's build folder.
  static var shaders: URL? {
    MLXShaders.locate(environment: environment, projectRoot: installation.dataRoot)
  }

  /// Models shipped inside the app bundle.
  static var bundledModels: URL? { Bundle.main.resourceURL?.appendingPathComponent("models") }

  /// Where models are downloaded from: Curio's public Hugging Face repository.
  static let defaultModelsURL = "https://huggingface.co/ElectricGoal/curio-models/resolve/main"

  /// A host serving converted models. `CURIO_MODELS_URL` or the bundle can point
  /// elsewhere; an empty value turns downloads off.
  static var remoteModels: URL? {
    let address = environment["CURIO_MODELS_URL"] ?? info("CurioModelsURL") ?? defaultModelsURL
    return address.isEmpty ? nil : URL(string: address)
  }
}

struct CurioApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @StateObject private var studio = Studio()

  var body: some Scene {
    Window("Curio", id: "main") {
      StudioView().environmentObject(studio).frame(minWidth: 980, minHeight: 650)
        // Folders opened from Finder, the Dock icon or `open -a` arrive here.
        .onOpenURL { url in _ = studio.handleDrop([url]) }
        .onAppear {
          delegate.studio = studio
          studio.start()
        }
    }
    // Without this, launching the app *with* a folder would not show the window.
    .handlesExternalEvents(matching: ["*"])
    .defaultSize(width: 1280, height: 820)
    // No title bar: the window's buttons sit on the app's own top row, beside its name.
    .windowStyle(.hiddenTitleBar)

    .commands {
      // Everything lives in the one window: ⌘, goes to its Settings page instead of opening another.
      CommandGroup(replacing: .appSettings) {
        Button("Settings…") { studio.page = .settings }.keyboardShortcut(",")
      }
      CommandGroup(replacing: .newItem) {
        Button("Add Album…") { studio.chooseFolder() }.keyboardShortcut("o")
        Menu("Open Album") {
          ForEach(studio.albumFolders, id: \.self) { url in
            Button(url.lastPathComponent) { studio.open(url) }
          }
        }.disabled(studio.albumFolders.isEmpty)
        Divider()
        Button("Show Folder in Finder") { studio.revealFolder() }
          .keyboardShortcut("r", modifiers: [.command, .shift]).disabled(studio.folder == nil)
      }
      CommandGroup(after: .undoRedo) {
        // ⌘Z stays with the text being typed; this undoes what happened to files.
        Button("Put Back Last Removed Photos") { studio.undoLastRemoval() }
          .keyboardShortcut("z", modifiers: [.command, .option])
          .disabled(studio.lastRemoval == nil || studio.activity != nil)
        // Every batch since the app was opened, newest first: a long clean-up is many of them.
        Menu("Put Back") {
          ForEach(studio.removals.reversed()) { removal in
            Button(removal.title) { studio.putBack(removal) }
          }
        }.disabled(studio.removals.isEmpty || studio.activity != nil)
      }
      CommandGroup(after: .textEditing) {
        Button("Find…") { studio.focusSearch() }.keyboardShortcut("f")
          .disabled(studio.folder == nil)
      }
      CommandMenu("Album") {
        Button("Show All Photos") {
          studio.page = .library
          studio.clearSearch()
        }.keyboardShortcut("0").disabled(studio.folder == nil)
        Button("Reload Folder") { studio.reloadLibrary() }.keyboardShortcut("r")
          .disabled(studio.folder == nil)
        Divider()
        Button(studio.hasIndex ? "Update Search Index" : "Index for Search") {
          studio.indexFolder()
        }.keyboardShortcut("u").disabled(studio.folder == nil || studio.activity != nil)
        Button("Find Duplicates") {
          studio.page = .duplicates
          studio.findDuplicates()
        }.keyboardShortcut("d", modifiers: [.command, .shift])
          .disabled(studio.folder == nil || studio.activity != nil)
        Button("Check a Folder for New Photos…") {
          studio.page = .duplicates
          studio.chooseFolderToCheck()
        }.disabled(studio.folder == nil || studio.activity != nil)
      }
    }
  }
}
