import Cocoa
import FlutterMacOS
import WebRTC

public class UniversalPipPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var eventSink: FlutterEventSink?
  private var lastError: String?
  private var isEnabled = false
  private var content: FloatingCallContent?
  private var panel: FloatingCallPanel?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = UniversalPipPlugin()
    let methods = FlutterMethodChannel(
      name: "universal_pip/methods",
      binaryMessenger: registrar.messenger
    )
    registrar.addMethodCallDelegate(instance, channel: methods)
    FlutterEventChannel(name: "universal_pip/events", binaryMessenger: registrar.messenger)
      .setStreamHandler(instance)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    switch call.method {
    case "isSystemPipSupported":
      result(true)
    case "getLastSystemPipError":
      result(lastError)
    case "configureSystemPip":
      isEnabled = arguments?["enabled"] as? Bool ?? false
      if !isEnabled { close() }
      result(nil)
    case "setNativeContent":
      content = FloatingCallContent(arguments)
      if let content { panel?.show(content) } else { close() }
      result(nil)
    case "enterSystemPip":
      result(open())
    case "exitSystemPip":
      close()
      result(true)
    case "updateSourceRectHint":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func open() -> Bool {
    guard isEnabled, let content else {
      lastError = isEnabled ? "No video call content to show." : "PiP is not enabled."
      return false
    }
    let panel = self.panel ?? FloatingCallPanel { [weak self] action in
      self?.handle(action)
    }
    self.panel = panel
    panel.show(content)
    lastError = nil
    eventSink?(true)
    return true
  }

  private func close() {
    guard let panel else { return }
    self.panel = nil
    panel.dismiss()
    eventSink?(false)
  }

  private func handle(_ action: FloatingCallAction) {
    switch action {
    case .returnToCall:
      close()
      FloatingCallPanel.bringAppForward()
    case .close:
      close()
    case .hangUp, .stopPresenting, .toggleMute, .toggleCamera:
      break
    }
    eventSink?(["type": "action", "action": action.rawValue])
  }
}

/// A button of the window; the raw values are the Dart enum's names.
enum FloatingCallAction: String {
  case returnToCall
  case hangUp
  case stopPresenting
  case toggleMute
  case toggleCamera
  case close
}

/// This user's microphone and camera, and the labels of the window's buttons.
struct FloatingCallControls {
  let isMuted: Bool
  let isCameraOn: Bool
  let canUseCamera: Bool
  let muteLabel: String
  let unmuteLabel: String
  let cameraLabel: String
  let returnLabel: String
  let minimizeLabel: String
  let closeLabel: String
  let hangUpLabel: String
  let stopPresentingLabel: String?

  init?(_ map: [String: Any]?) {
    guard let map else { return nil }
    isMuted = map["isMuted"] as? Bool ?? false
    isCameraOn = map["isCameraOn"] as? Bool ?? false
    canUseCamera = map["canUseCamera"] as? Bool ?? false
    muteLabel = map["muteLabel"] as? String ?? ""
    unmuteLabel = map["unmuteLabel"] as? String ?? ""
    cameraLabel = map["cameraLabel"] as? String ?? ""
    returnLabel = map["returnLabel"] as? String ?? ""
    minimizeLabel = map["minimizeLabel"] as? String ?? ""
    closeLabel = map["closeLabel"] as? String ?? ""
    hangUpLabel = map["hangUpLabel"] as? String ?? ""
    stopPresentingLabel = map["stopPresentingLabel"] as? String
  }
}

/// One cell of the window: a person, or the screen they share.
struct FloatingCallPerson {
  let id: String
  let name: String
  let initials: String
  let trackId: String?
  let showsVideo: Bool
  let isMuted: Bool
  let isSpeaking: Bool
  let isScreen: Bool
  let avatarUrl: URL?
  let avatarFallbackUrl: URL?
  let avatarAuthToken: String?

  init(_ person: [String: Any]) {
    let name = person["displayName"] as? String ?? ""
    id = person["id"] as? String ?? name
    self.name = name
    initials = (person["avatarFallbackText"] as? String)
      ?? FloatingCallPerson.initials(of: name)
    let trackId = (person["nativeVideoTrackId"] as? String)?
      .trimmingCharacters(in: .whitespaces)
    self.trackId = trackId?.isEmpty == false ? trackId : nil
    showsVideo = (person["isCameraEnabled"] as? Bool ?? false) && self.trackId != nil
    isMuted = person["isMuted"] as? Bool ?? false
    isSpeaking = person["isSpeaking"] as? Bool ?? false
    isScreen = person["isScreen"] as? Bool ?? false
    avatarUrl = (person["avatarUrl"] as? String).flatMap(URL.init(string:))
    avatarFallbackUrl = (person["avatarFallbackUrl"] as? String).flatMap(URL.init(string:))
    avatarAuthToken = person["avatarAuthToken"] as? String
  }

  private static func initials(of name: String) -> String {
    let words = name.split(separator: " ").prefix(2)
    return words.compactMap(\.first).map(String.init).joined().uppercased()
  }
}

/// How the cells stack: how many, and whether a line parts the shared screen
/// from the people under it.
struct FloatingCallShape: Equatable {
  var cells = 1
  var isSplit = false
}

/// The cells the app sends, one above the other in its order.
struct FloatingCallContent {
  let people: [FloatingCallPerson]
  let backgroundColor: NSColor
  let profileColor: NSColor
  let cellColor: NSColor
  let speakingColor: NSColor
  let controls: FloatingCallControls?

  var shape: FloatingCallShape {
    FloatingCallShape(cells: people.count, isSplit: people.count > 1 && people[0].isScreen)
  }

  init?(_ map: [String: Any]?) {
    guard let map, map["type"] as? String == "videoCall",
      let people = map["participants"] as? [[String: Any]], !people.isEmpty
    else { return nil }
    self.people = people.map(FloatingCallPerson.init)
    backgroundColor = NSColor(argb: map["backgroundColor"]) ?? .black
    profileColor = NSColor(argb: map["profileBackgroundColor"]) ?? .darkGray
    cellColor = NSColor(argb: map["cellColor"]) ?? NSColor(white: 0.16, alpha: 1)
    speakingColor = NSColor(argb: map["speakingColor"]) ?? .controlAccentColor
    controls = FloatingCallControls(map["desktopControls"] as? [String: Any])
  }
}

final class FloatingCallPanel: NSPanel {
  static let defaultWidth: CGFloat = 320
  private static let margin: CGFloat = 20

  /// Where the user left it, and at what size, for the next time it opens.
  private static var lastFrame: NSRect?

  private let callView: FloatingCallView

  /// The header, over the cells at 16:9 one above the other, narrower if
  /// they would be taller than [maxHeight].
  static func size(
    width: CGFloat,
    shape: FloatingCallShape,
    maxHeight: CGFloat = .greatestFiniteMagnitude
  ) -> NSSize {
    let inset = FloatingCallView.inset(shape)
    let chrome = FloatingCallView.headerHeight + inset * 2 + FloatingCallView.gaps(shape)
    let heightPerWidth = CGFloat(max(shape.cells, 1)) * 9 / 16
    let cellWidth = max(0, min(width - inset * 2, (maxHeight - chrome) / heightPerWidth))
    return NSSize(width: cellWidth + inset * 2, height: chrome + cellWidth * heightPerWidth)
  }

  init(onAction: @escaping (FloatingCallAction) -> Void) {
    let size = FloatingCallPanel.size(
      width: FloatingCallPanel.defaultWidth,
      shape: FloatingCallShape()
    )
    callView = FloatingCallView(frame: NSRect(origin: .zero, size: size), onAction: onAction)
    super.init(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.borderless, .nonactivatingPanel, .miniaturizable],
      backing: .buffered,
      defer: false
    )
    isFloatingPanel = true
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    backgroundColor = .clear
    isOpaque = false
    hasShadow = true
    sharingType = .none
    contentView = callView
  }

  override var canBecomeKey: Bool { true }

  func show(_ content: FloatingCallContent) {
    title = content.people.first?.name ?? ""
    let shape = content.shape
    let isNewShape = shape != callView.shape
    callView.show(content)
    guard !isMiniaturized else { return }
    if !isVisible {
      let anchor = FloatingCallPanel.lastFrame ?? defaultFrame(shape: shape)
      setFrame(fitting(anchor, shape: shape), display: true)
      orderFrontRegardless()
    } else if isNewShape {
      setFrame(fitting(frame, shape: shape), display: true)
    }
  }

  /// [anchor]'s width, as tall as [shape] needs, kept on the screen. Its
  /// bottom-right corner stays put, as the Windows window's does, or its
  /// top-left one while the user drags the bottom-right one.
  func fitting(_ anchor: NSRect, shape: FloatingCallShape, keepsTopLeft: Bool = false) -> NSRect {
    let visible = (screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? .zero
    let size = FloatingCallPanel.size(width: anchor.width, shape: shape, maxHeight: visible.height)
    var fitted = NSRect(
      x: keepsTopLeft ? anchor.minX : anchor.maxX - size.width,
      y: keepsTopLeft ? anchor.maxY - size.height : anchor.minY,
      width: size.width,
      height: size.height
    )
    if fitted.minY < visible.minY { fitted.origin.y = visible.minY }
    if fitted.maxY > visible.maxY { fitted.origin.y = visible.maxY - fitted.height }
    return fitted
  }

  func dismiss() {
    if !isMiniaturized { FloatingCallPanel.lastFrame = frame }
    callView.stopVideo()
    orderOut(nil)
  }

  private func defaultFrame(shape: FloatingCallShape) -> NSRect {
    let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? .zero
    let size = FloatingCallPanel.size(
      width: FloatingCallPanel.defaultWidth,
      shape: shape,
      maxHeight: visible.height
    )
    return NSRect(
      x: visible.maxX - size.width - FloatingCallPanel.margin,
      y: visible.minY + FloatingCallPanel.margin,
      width: size.width,
      height: size.height
    )
  }

  static func bringAppForward() {
    NSApp.unhide(nil)
    NSApp.activate(ignoringOtherApps: true)
    for window in NSApp.windows where !(window is FloatingCallPanel) && window.canBecomeMain {
      if window.isMiniaturized { window.deminiaturize(nil) }
      window.makeKeyAndOrderFront(nil)
    }
  }
}

final class FloatingCallView: NSView {
  private let onAction: (FloatingCallAction) -> Void
  private let header = NSView()
  private let muteButton: CircleButton
  private let cameraButton: CircleButton
  private let stopPresentingButton: CircleButton
  private let hangUpButton: CircleButton
  private let returnButton: CircleButton
  private let minimizeButton: CircleButton
  private let closeButton: CircleButton
  private let separator = NSView()

  static let headerHeight: CGFloat = 30

  /// Around the cells and between them, when there are several.
  static let cellSpacing: CGFloat = 6
  static let cellRadius: CGFloat = 8
  private static let separatorInset: CGFloat = 6

  static func inset(_ shape: FloatingCallShape) -> CGFloat {
    shape.cells > 1 ? cellSpacing : 0
  }

  /// Between the cells, with the line under the shared screen.
  static func gaps(_ shape: FloatingCallShape) -> CGFloat {
    cellSpacing * CGFloat(max(shape.cells - 1, 0)) + (shape.isSplit ? cellSpacing + 1 : 0)
  }

  /// The cells in the app's order, each keeping its video as they move.
  private var stages: [FloatingCallStage] = []
  private(set) var shape = FloatingCallShape()

  private var dragStart: NSPoint?
  private var didDrag = false

  /// Dragging the bottom-right corner resizes instead of moving.
  private var isResizing = false
  private static let resizeCorner: CGFloat = 18
  private static let minWidth: CGFloat = 240
  private static let maxWidth: CGFloat = 640

  init(frame: NSRect, onAction: @escaping (FloatingCallAction) -> Void) {
    self.onAction = onAction
    let quiet = FloatingCallView.quiet
    muteButton = CircleButton(symbol: "mic.fill", background: quiet) { onAction(.toggleMute) }
    cameraButton = CircleButton(symbol: "video.fill", background: quiet) {
      onAction(.toggleCamera)
    }
    stopPresentingButton = CircleButton(
      symbol: "rectangle.on.rectangle.slash",
      fallbackSymbol: "stop.fill",
      background: quiet
    ) { onAction(.stopPresenting) }
    hangUpButton = CircleButton(symbol: "phone.down.fill", background: .systemRed) {
      onAction(.hangUp)
    }
    returnButton = CircleButton(
      symbol: "arrow.up.left.and.arrow.down.right",
      background: quiet
    ) { onAction(.returnToCall) }
    minimizeButton = CircleButton(symbol: "minus", background: quiet) {}
    closeButton = CircleButton(symbol: "xmark", background: quiet) { onAction(.close) }
    super.init(frame: frame)
    wantsLayer = true
    layer?.cornerRadius = 12
    layer?.masksToBounds = true
    layer?.borderWidth = 1
    layer?.borderColor = NSColor.white.withAlphaComponent(0.3).cgColor

    header.wantsLayer = true
    header.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.92).cgColor
    minimizeButton.onPress = { [weak self] in self?.window?.miniaturize(nil) }
    (callButtons + windowButtons).forEach(header.addSubview)
    separator.wantsLayer = true
    separator.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
    addSubview(separator)
    addSubview(header)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  private static let quiet = NSColor.white.withAlphaComponent(0.16)

  /// Acting on the call, at the start of the header.
  private var callButtons: [CircleButton] {
    [muteButton, cameraButton, stopPresentingButton, hangUpButton]
  }

  /// Acting on the window, at its end.
  private var windowButtons: [CircleButton] { [returnButton, minimizeButton, closeButton] }

  func show(_ content: FloatingCallContent) {
    layer?.backgroundColor = content.backgroundColor.cgColor
    showControls(content.controls)
    let shown = Dictionary(stages.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let next = content.people.map { shown[$0.id] ?? FloatingCallStage(id: $0.id) }
    for stage in stages where !next.contains(where: { $0 === stage }) {
      stage.stopVideo()
      stage.removeFromSuperview()
    }
    let isCard = content.people.count > 1
    for (stage, person) in zip(next, content.people) {
      if stage.superview == nil { addSubview(stage, positioned: .below, relativeTo: header) }
      stage.show(person, in: content, isCard: isCard)
    }
    stages = next
    shape = content.shape
    needsLayout = true
  }

  func stopVideo() { stages.forEach { $0.stopVideo() } }

  /// Without controls, only the window's own buttons work.
  private func showControls(_ controls: FloatingCallControls?) {
    [muteButton, cameraButton, stopPresentingButton].forEach { $0.isHidden = controls == nil }
    guard let controls else { return }
    muteButton.setSymbol(controls.isMuted ? "mic.slash.fill" : "mic.fill")
    FloatingCallView.setOff(muteButton, controls.isMuted)
    muteButton.label = controls.isMuted ? controls.unmuteLabel : controls.muteLabel
    cameraButton.setSymbol(controls.isCameraOn ? "video.fill" : "video.slash.fill")
    FloatingCallView.setOff(cameraButton, !controls.isCameraOn)
    cameraButton.label = controls.cameraLabel
    cameraButton.isEnabled = controls.canUseCamera
    stopPresentingButton.isHidden = controls.stopPresentingLabel == nil
    stopPresentingButton.label = controls.stopPresentingLabel
    hangUpButton.label = controls.hangUpLabel
    returnButton.label = controls.returnLabel
    minimizeButton.label = controls.minimizeLabel
    closeButton.label = controls.closeLabel
    needsLayout = true
  }

  /// Muted, or the camera off: a light button, as in the call's controls.
  private static func setOff(_ button: CircleButton, _ isOff: Bool) {
    button.background = isOff ? .white : quiet
    button.tint = isOff ? .black : .white
  }

  override func layout() {
    super.layout()
    let headerHeight = FloatingCallView.headerHeight
    header.frame = CGRect(x: 0, y: bounds.height - headerHeight, width: bounds.width, height: headerHeight)
    layoutHeader()

    // The first cell at the top, under the header.
    separator.isHidden = !shape.isSplit
    guard !stages.isEmpty else { return }
    let inset = FloatingCallView.inset(shape)
    let gap = FloatingCallView.cellSpacing
    let width = max(0, bounds.width - inset * 2)
    let height = max(
      0,
      (bounds.height - headerHeight - inset * 2 - FloatingCallView.gaps(shape))
        / CGFloat(stages.count)
    )
    var y = bounds.height - headerHeight - inset
    for (index, stage) in stages.enumerated() {
      if index > 0 { y -= gap }
      if index == 1, shape.isSplit {
        let lineInset = inset + FloatingCallView.separatorInset
        separator.frame = CGRect(x: lineInset, y: y - 1, width: max(0, bounds.width - lineInset * 2), height: 1)
        y -= 1 + gap
      }
      y -= height
      stage.frame = CGRect(x: inset, y: y, width: width, height: height)
    }
  }

  /// The call's buttons from the start, the window's from the end.
  private func layoutHeader() {
    let size = CircleButton.size
    let gap: CGFloat = 6
    let padding: CGFloat = 8
    let y = (FloatingCallView.headerHeight - size) / 2
    var x = padding
    for button in callButtons where !button.isHidden {
      button.frame = CGRect(x: x, y: y, width: size, height: size)
      x += size + gap
    }
    x = header.bounds.width - padding
    for button in windowButtons.reversed() where !button.isHidden {
      x -= size
      button.frame = CGRect(x: x, y: y, width: size, height: size)
      x -= gap
    }
  }

  private var resizeCornerRect: NSRect {
    let side = FloatingCallView.resizeCorner
    return NSRect(x: bounds.width - side, y: 0, width: side, height: side)
  }

  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(resizeCornerRect, cursor: .crosshair)
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    var view = super.hitTest(point)
    while let current = view, !(current is CircleButton), current !== self {
      view = current.superview
    }
    return view == nil ? nil : (view is CircleButton ? view : self)
  }

  override func mouseDown(with event: NSEvent) {
    dragStart = NSEvent.mouseLocation
    didDrag = false
    isResizing = resizeCornerRect.contains(convert(event.locationInWindow, from: nil))
  }

  override func mouseDragged(with event: NSEvent) {
    guard let window, let start = dragStart else { return }
    let now = NSEvent.mouseLocation
    let dx = now.x - start.x
    let dy = now.y - start.y
    if !didDrag, abs(dx) + abs(dy) < 3 { return }
    didDrag = true
    if isResizing {
      resize(window, by: dx)
    } else {
      window.setFrameOrigin(NSPoint(x: window.frame.origin.x + dx, y: window.frame.origin.y + dy))
    }
    dragStart = now
  }

  /// Wider or narrower, each cell staying 16:9 and the top-left corner put.
  private func resize(_ window: NSWindow, by dx: CGFloat) {
    let width = min(
      max(window.frame.width + dx, FloatingCallView.minWidth),
      FloatingCallView.maxWidth
    )
    let anchor = NSRect(x: window.frame.minX, y: window.frame.minY, width: width, height: window.frame.height)
    guard let panel = window as? FloatingCallPanel else { return }
    window.setFrame(panel.fitting(anchor, shape: shape, keepsTopLeft: true), display: true)
  }

  override func mouseUp(with event: NSEvent) {
    defer {
      dragStart = nil
      isResizing = false
    }
    if !didDrag { onAction(.returnToCall) }
  }
}

/// One cell: the person's video, or their picture, with their name.
final class FloatingCallStage: NSView, RTCVideoViewDelegate {
  let id: String
  private let videoView = RTCMTLVideoView(frame: .zero)
  private let avatar = AvatarView()
  private let nameLabel = NSTextField(labelWithString: "")
  private let muteIcon = NSImageView()
  private let caption = NSView()

  private var videoSize = CGSize.zero
  private var track: RTCVideoTrack?
  private var trackId: String?

  private static let captionHeight: CGFloat = 22
  private static let captionPadding: CGFloat = 10
  private static let iconSize: CGFloat = 12
  private static let iconGap: CGFloat = 5

  init(id: String) {
    self.id = id
    super.init(frame: .zero)
    wantsLayer = true
    layer?.masksToBounds = true

    videoView.delegate = self
    addSubview(videoView)
    addSubview(avatar)

    nameLabel.textColor = .white
    nameLabel.font = .systemFont(ofSize: 12, weight: .medium)
    nameLabel.lineBreakMode = .byTruncatingTail
    muteIcon.image = NSImage(systemSymbolName: "mic.slash.fill", accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))
    muteIcon.contentTintColor = .white
    muteIcon.imageScaling = .scaleProportionallyDown
    caption.wantsLayer = true
    caption.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.5).cgColor
    caption.layer?.cornerRadius = FloatingCallStage.captionHeight / 2
    caption.addSubview(nameLabel)
    caption.addSubview(muteIcon)
    addSubview(caption)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  /// With several cells, each is a card of its own; whoever speaks is
  /// outlined either way.
  func show(_ person: FloatingCallPerson, in content: FloatingCallContent, isCard: Bool) {
    nameLabel.stringValue = person.name
    muteIcon.isHidden = !person.isMuted
    avatar.show(person, profileColor: content.profileColor)
    attach(trackId: person.showsVideo ? person.trackId : nil)
    videoView.isHidden = track == nil
    avatar.isHidden = track != nil
    layer?.backgroundColor = (track != nil || person.isScreen ? NSColor.black : content.cellColor).cgColor
    layer?.cornerRadius = isCard ? FloatingCallView.cellRadius : 0
    layer?.borderWidth = person.isSpeaking ? 2 : (isCard ? 1 : 0)
    layer?.borderColor = (person.isSpeaking
      ? content.speakingColor
      : NSColor.white.withAlphaComponent(0.08)).cgColor
    needsLayout = true
  }

  func stopVideo() { attach(trackId: nil) }

  private func attach(trackId: String?) {
    guard trackId != self.trackId else { return }
    track?.remove(videoView)
    track = nil
    self.trackId = trackId
    videoSize = .zero
    guard let trackId, let found = WebRTCTracks.video(id: trackId) else { return }
    found.add(videoView)
    track = found
  }

  override func layout() {
    super.layout()
    if videoSize.width > 0, videoSize.height > 0, bounds.height > 0 {
      let scale = min(bounds.width / videoSize.width, bounds.height / videoSize.height)
      let size = CGSize(width: videoSize.width * scale, height: videoSize.height * scale)
      videoView.frame = CGRect(
        x: (bounds.width - size.width) / 2,
        y: (bounds.height - size.height) / 2,
        width: size.width,
        height: size.height
      )
    } else {
      videoView.frame = bounds
    }
    avatar.frame = bounds
    layoutCaption()
  }

  private func layoutCaption() {
    let height = FloatingCallStage.captionHeight
    let padding = FloatingCallStage.captionPadding
    let icon = muteIcon.isHidden ? 0 : FloatingCallStage.iconGap + FloatingCallStage.iconSize
    let maxLabel = bounds.width - 16 - padding * 2 - icon
    let label = nameLabel.fittingSize
    let labelWidth = max(0, min(label.width, maxLabel))
    nameLabel.frame = CGRect(
      x: padding,
      y: (height - label.height) / 2,
      width: labelWidth,
      height: label.height
    )
    muteIcon.frame = CGRect(
      x: padding + labelWidth + FloatingCallStage.iconGap,
      y: (height - FloatingCallStage.iconSize) / 2,
      width: FloatingCallStage.iconSize,
      height: FloatingCallStage.iconSize
    )
    caption.frame = CGRect(x: 8, y: 8, width: padding * 2 + labelWidth + icon, height: height)
  }

  func videoView(_ videoView: RTCVideoRenderer, didChangeVideoSize size: CGSize) {
    DispatchQueue.main.async { [weak self] in
      self?.videoSize = size
      self?.needsLayout = true
    }
  }
}

final class AvatarView: NSView {
  private let circle = NSView()
  private let initials = NSTextField(labelWithString: "")
  private let image = NSImageView()
  private var loadedUrl: URL?
  private var task: URLSessionDataTask?

  override init(frame: NSRect) {
    super.init(frame: frame)
    circle.wantsLayer = true
    circle.layer?.masksToBounds = true
    initials.textColor = .white
    initials.font = .systemFont(ofSize: 22, weight: .semibold)
    initials.alignment = .center
    image.imageScaling = .scaleProportionallyUpOrDown
    circle.addSubview(initials)
    circle.addSubview(image)
    addSubview(circle)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func show(_ person: FloatingCallPerson, profileColor: NSColor) {
    circle.layer?.backgroundColor = profileColor.cgColor
    initials.stringValue = person.initials
    load(person.avatarUrl ?? person.avatarFallbackUrl, token: person.avatarAuthToken)
  }

  override func layout() {
    super.layout()
    let side = min(bounds.width, bounds.height) * 0.42
    circle.frame = CGRect(
      x: (bounds.width - side) / 2,
      y: (bounds.height - side) / 2,
      width: side,
      height: side
    )
    circle.layer?.cornerRadius = side / 2
    image.frame = circle.bounds
    let textHeight = initials.fittingSize.height
    initials.frame = CGRect(x: 0, y: (side - textHeight) / 2, width: side, height: textHeight)
  }

  private func load(_ url: URL?, token: String?) {
    guard url != loadedUrl else { return }
    loadedUrl = url
    task?.cancel()
    image.image = nil
    guard let url else { return }
    var request = URLRequest(url: url)
    if let token, !token.isEmpty {
      request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
    task = URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
      guard let data, let picture = NSImage(data: data) else { return }
      DispatchQueue.main.async {
        guard self?.loadedUrl == url else { return }
        self?.image.image = picture
      }
    }
    task?.resume()
  }
}

final class CircleButton: NSView {
  static let size: CGFloat = 22

  var onPress: () -> Void
  private let icon = NSImageView()

  var background: NSColor {
    didSet { layer?.backgroundColor = background.cgColor }
  }

  var tint: NSColor = .white {
    didSet { icon.contentTintColor = tint }
  }

  var label: String? {
    didSet {
      toolTip = label
      setAccessibilityLabel(label)
    }
  }

  var isEnabled = true {
    didSet { alphaValue = isEnabled ? 1 : 0.4 }
  }

  init(
    symbol: String,
    fallbackSymbol: String? = nil,
    background: NSColor,
    onPress: @escaping () -> Void
  ) {
    self.onPress = onPress
    self.background = background
    super.init(frame: NSRect(x: 0, y: 0, width: CircleButton.size, height: CircleButton.size))
    wantsLayer = true
    layer?.backgroundColor = background.cgColor
    layer?.cornerRadius = CircleButton.size / 2
    layer?.masksToBounds = true
    icon.contentTintColor = .white
    addSubview(icon)
    setSymbol(symbol, fallback: fallbackSymbol)
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func setSymbol(_ symbol: String, fallback: String? = nil) {
    let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
      ?? fallback.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
    icon.image = image?.withSymbolConfiguration(.init(pointSize: 10, weight: .bold))
  }

  override func layout() {
    super.layout()
    layer?.cornerRadius = bounds.height / 2
    icon.frame = bounds.insetBy(dx: 5, dy: 5)
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    guard isEnabled else { return }
    layer?.backgroundColor = background.blended(withFraction: 0.25, of: .black)?.cgColor
  }

  override func mouseDragged(with event: NSEvent) {}

  override func mouseUp(with event: NSEvent) {
    guard isEnabled else { return }
    layer?.backgroundColor = background.cgColor
    let point = convert(event.locationInWindow, from: nil)
    if bounds.contains(point) { onPress() }
  }

  override func accessibilityPerformPress() -> Bool {
    guard isEnabled else { return false }
    onPress()
    return true
  }
}

enum WebRTCTracks {
  static func video(id: String) -> RTCVideoTrack? {
    guard let pluginClass = NSClassFromString("FlutterWebRTCPlugin") as AnyObject?,
      pluginClass.responds(to: NSSelectorFromString("sharedSingleton")),
      let plugin = pluginClass.perform(NSSelectorFromString("sharedSingleton"))?
        .takeUnretainedValue() as? NSObject
    else { return nil }

    let byId = NSSelectorFromString("trackForId:peerConnectionId:")
    if plugin.responds(to: byId),
      let track = plugin.perform(byId, with: id, with: nil)?.takeUnretainedValue()
        as? RTCVideoTrack
    {
      return track
    }

    if let streams = plugin.value(forKey: "localStreams") as? [String: RTCMediaStream] {
      for stream in streams.values {
        if let track = stream.videoTracks.first(where: { $0.trackId == id }) { return track }
      }
    }
    if let connections = plugin.value(forKey: "peerConnections") as? [String: RTCPeerConnection] {
      for connection in connections.values {
        for receiver in connection.receivers {
          if let track = receiver.track as? RTCVideoTrack, track.trackId == id { return track }
        }
      }
    }
    return nil
  }
}

extension NSColor {
  convenience init?(argb value: Any?) {
    guard let value = (value as? NSNumber)?.uint32Value else { return nil }
    self.init(
      srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
      green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255,
      alpha: CGFloat((value >> 24) & 0xFF) / 255
    )
  }
}
