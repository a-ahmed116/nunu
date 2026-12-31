import AVFoundation
import AVKit
import UIKit
import WebRTC
import flutter_webrtc

enum PipRim: String {
    case quiet
    case crying
    case lost
    case none

    var color: UIColor {
        switch self {
        case .quiet: return UIColor(red: 0x7F / 255, green: 0xCD / 255, blue: 0xB0 / 255, alpha: 1)
        case .crying: return UIColor(red: 0xFF / 255, green: 0xB0 / 255, blue: 0x20 / 255, alpha: 1)
        case .lost: return UIColor(red: 0xFF / 255, green: 0x5A / 255, blue: 0x4F / 255, alpha: 1)
        case .none: return .clear
        }
    }

    var width: CGFloat {
        switch self {
        case .quiet: return 3
        case .crying, .lost: return 5
        case .none: return 0
        }
    }
}

final class PipFrameForwarder: NSObject, RTCVideoRenderer {
    private weak var view: FlutterRTCVideoPlatformView?

    init(view: FlutterRTCVideoPlatformView) {
        self.view = view
    }

    func setSize(_ size: CGSize) {}

    func renderFrame(_ frame: RTCVideoFrame?) {
        view?.renderFrame(frame)
    }
}

final class PipController: NSObject, AVPictureInPictureControllerDelegate {
    var onModeChanged: ((Bool) -> Void)?
    var onFailure: ((String) -> Void)?
    var onNote: ((String) -> Void)?
    private var possibleWatch: NSKeyValueObservation?

    private var contentController: AVPictureInPictureVideoCallViewController?
    private var videoView: FlutterRTCVideoPlatformView?
    private var forwarder: PipFrameForwarder?
    private var controller: AVPictureInPictureController?
    private var track: RTCVideoTrack?
    private var trackId: String?
    private var rim: PipRim = .none

    static var isSupported: Bool {
        AVPictureInPictureController.isPictureInPictureSupported()
    }

    var isActive: Bool {
        controller?.isPictureInPictureActive == true
    }

    func attach(trackId: String, sourceView: UIView, autoEnter: Bool) -> Bool {
        if self.trackId == trackId, controller != nil {
            controller?.canStartPictureInPictureAutomaticallyFromInline = autoEnter
            return true
        }
        detach()
        guard Self.isSupported,
              sourceView.window != nil,
              let remote = FlutterWebRTCPlugin.sharedSingleton()?.remoteTrack(forId: trackId) as? RTCVideoTrack
        else { return false }

        let contentController = AVPictureInPictureVideoCallViewController()
        let view = FlutterRTCVideoPlatformView(frame: contentController.view.bounds)
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentController.view.addSubview(view)
        contentController.view.backgroundColor = .black
        contentController.preferredContentSize = CGSize(width: 1080, height: 1920)
        let forwarder = PipFrameForwarder(view: view)
        remote.add(forwarder)

        let source = AVPictureInPictureController.ContentSource(
            activeVideoCallSourceView: sourceView,
            contentViewController: contentController
        )
        let pip = AVPictureInPictureController(contentSource: source)
        pip.canStartPictureInPictureAutomaticallyFromInline = autoEnter
        pip.delegate = self
        possibleWatch = pip.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] controller, _ in
            self?.onNote?("window possible \(controller.isPictureInPicturePossible)")
        }
        onNote?("window supported \(Self.isSupported)")
        onNote?("window attached")

        self.contentController = contentController
        self.trackId = trackId
        track = remote
        videoView = view
        self.forwarder = forwarder
        controller = pip
        setRim(rim)
        return true
    }

    func detach() {
        controller?.canStartPictureInPictureAutomaticallyFromInline = false
        controller?.stopPictureInPicture()
        controller?.contentSource = nil
        controller = nil
        possibleWatch = nil
        if let forwarder { track?.remove(forwarder) }
        forwarder = nil
        videoView?.removeFromSuperview()
        videoView = nil
        track = nil
        trackId = nil
        contentController = nil
    }

    func setAutoEnter(_ enabled: Bool) {
        controller?.canStartPictureInPictureAutomaticallyFromInline = enabled
    }

    func setRim(_ rim: PipRim) {
        self.rim = rim
        DispatchQueue.main.async {
            self.contentController?.view.layer.borderColor = rim.color.cgColor
            self.contentController?.view.layer.borderWidth = rim.width
        }
    }

    func pictureInPictureControllerWillStartPictureInPicture(_ controller: AVPictureInPictureController) {
        onNote?("window will start")
    }

    func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        onNote?("window started")
        onModeChanged?(true)
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        onNote?("window stopped")
        onModeChanged?(false)
    }

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        let ns = error as NSError
        onFailure?("\(ns.domain) \(ns.code)")
        onNote?("window failed \(ns.domain) \(ns.code)")
    }

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }
}
