//
//  CMDisplayUpdateLink.swift
//  Cashmere
//
//  Created by Evgenij Lutz with AI assistance on 18.12.26.
//

import CMPlatform
import QuartzCore


/// Delivers display-synchronized updates for a view on the main actor.
///
/// Retain the link for as long as updates are needed. Capture the owner weakly in the callback
/// if it owns the link. Releasing the link stops updates.
///
///     let link = CMDisplayUpdateLink(view: self) { [weak self] timestamp in
///         self?.drawFrame(at: timestamp)
///     }
///     link.isEnabled = true
@MainActor
public final class CMDisplayUpdateLink {
    #if os(macOS)
    private let _link: CADisplayLink

    // The run loop retains the display link, which retains its target. Keep the owner out of that chain.
    @MainActor
    private final class Target: NSObject {
        weak var owner: CMDisplayUpdateLink?


        @objc func step(_ link: CADisplayLink) {
            owner?._update(link.targetTimestamp)
        }
    }
    #else
    private let _link: UIUpdateLink
    #endif

    private let _update: @MainActor (TimeInterval) -> Void

    /// Enables continuous updates while the view is onscreen. Newly created links are disabled.
    public var isEnabled: Bool {
        get {
            #if os(macOS)
            _link.isPaused == false
            #else
            _link.isEnabled
            #endif
        }
        set {
            #if os(macOS)
            _link.isPaused = newValue == false
            #else
            _link.isEnabled = newValue
            #endif
        }
    }

    /// Requests 60–120 Hz by default, preferring 120 Hz. The system chooses the actual cadence.
    public var preferredFrameRateRange: CAFrameRateRange {
        get {
            _link.preferredFrameRateRange
        }
        set {
            _link.preferredFrameRateRange = newValue
        }
    }


    /// Creates a link synchronized with the display containing the supplied view.
    /// The callback receives the predicted presentation time in seconds, using CADisplayLink.targetTimestamp
    /// on macOS and UIUpdateInfo.estimatedPresentationTime on iOS. Use elapsed time to handle skipped frames.
    public init(
        view: PlatformView,
        update: @escaping @MainActor (_ targetTimestamp: TimeInterval) -> Void
    ) {
        _update = update
        #if os(macOS)
        let target = Target()
        _link = view.displayLink(target: target, selector: #selector(Target.step(_:)))
        _link.isPaused = true
        target.owner = self
        _link.add(to: .main, forMode: .default)
        _link.add(to: .main, forMode: .eventTracking)
        _link.add(to: .main, forMode: .common)
        #else
        _link = UIUpdateLink(view: view)
        _link.addAction { [weak self] _, info in
            self?._update(info.estimatedPresentationTime)
        }
        _link.requiresContinuousUpdates = true
        _link.wantsImmediatePresentation = true
        _link.isEnabled = false
        #endif
        preferredFrameRateRange = .init(minimum: 60, maximum: 120, preferred: 120)
    }


    isolated deinit {
        #if os(macOS)
        _link.invalidate()
        #else
        _link.isEnabled = false
        #endif
    }
}
