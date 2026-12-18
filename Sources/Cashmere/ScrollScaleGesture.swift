//
//  ScrollScaleGesture.swift
//  Cashmere
//
//  Created by Evgenij Lutz with AI assistance on 18.12.26.
//

import QuartzCore


/// Tracks horizontal movement from a fixed baseline until the first participating finger lifts.
@MainActor
public final class ScrollScaleGesture {
    public struct Movement {
        public let origin: CGFloat
        public let midpoint: CGFloat
        public let scale: CGFloat
        public let isPinch: Bool
    }

    public var onTouchDown: (() -> Void)?
    public var onBegin: (() -> Void)?
    public var onMove: ((Movement) -> Void)?

    /// Reports horizontal points per second. Pinches, cancellations and stale samples have zero velocity.
    public var onEnd: ((CGFloat) -> Void)?

    private var _touches: [CMTouchRecord] = []
    private var _active = false
    private var _waiting = false
    private var _origin: CGFloat = 0
    private var _distance: CGFloat = 0
    private var _lastX: CGFloat = 0
    private var _lastTime: TimeInterval = 0
    private var _velocity: CGFloat = 0


    public init() {}


    public func reset() {
        _touches.removeAll()
        _active = false
        _waiting = false
        _velocity = 0
    }


    /// Snapshot coordinates because platform touch records are updated in place.
    public func rebase() {
        guard let first = _touches.first, let last = _touches.last else {
            return
        }
        _origin = (first.location.x + last.location.x) / 2
        _distance = abs(first.location.x - last.location.x)
        _lastX = _origin
        _lastTime = CACurrentMediaTime()
        _velocity = 0
    }


    public func down(_ touch: CMTouchRecord) {
        onTouchDown?()
        guard _active == false, _waiting == false else {
            return
        }
        _touches.append(touch)
        rebase()
    }


    public func move(_ touch: CMTouchRecord) {
        guard _waiting == false, (1...2).contains(_touches.count),
              _touches.contains(where: { $0 === touch }) else {
            return
        }
        if _active == false {
            _active = true
            onBegin?()
        }
        let pinch = _touches.count == 2
        if pinch && _distance < 1 {
            rebase()
            return
        }
        let a = _touches[0].location.x
        let b = _touches[_touches.count - 1].location.x
        let midpoint = (a + b) / 2
        let now = CACurrentMediaTime()
        let elapsed = now - _lastTime
        if elapsed >= 0.004 {
            let velocity = (midpoint - _lastX) / elapsed
            _velocity = elapsed > 0.1 ? 0 : (_velocity + velocity) / 2
            _lastX = midpoint
            _lastTime = now
        }
        onMove?(.init(
            origin: _origin,
            midpoint: midpoint,
            scale: pinch ? max(0.001, abs(a - b) / _distance) : 1,
            isPinch: pinch
        ))
    }


    public func end(_ touch: CMTouchRecord, cancelled: Bool = false) {
        guard let index = _touches.firstIndex(where: { $0 === touch }) else {
            return
        }
        let canGlide = cancelled == false && _touches.count == 1 && CACurrentMediaTime() - _lastTime < 0.08
        _touches.remove(at: index)
        if _touches.isEmpty {
            _waiting = false
        }
        if _active {
            _active = false
            _waiting = _touches.isEmpty == false
            onEnd?(canGlide ? _velocity : 0)
        }
        rebase()
    }
}
