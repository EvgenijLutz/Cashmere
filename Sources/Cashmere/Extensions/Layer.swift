//
//  Layer.swift
//  Cashmere
//
//  Created by Evgenij Lutz on 03.06.25.
//

import CoreGraphics
import CMPlatform


@MainActor
public extension CATransaction {
    private static var _disabledActions: Bool = false
    fileprivate static var _immediateLayout = false


    /// Resolve the enclosing animation once. Unanimated interactive passes can write directly when no animation needs cancelling.
    static func withLayoutUpdates(_ action: () -> Void) {
        let previous = _immediateLayout
        _immediateLayout = getCurrentUIAnimationDuration() <= 0.01
        defer {
            _immediateLayout = previous
        }
        if _immediateLayout {
            withoutImplicitAnimations(action)
        }
        else {
            action()
        }
    }


    static func withoutImplicitAnimations(_ action: () -> Void) {
        if _disabledActions {
            action()
            return
        }
        
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        _disabledActions = true
        action()
        _disabledActions = false
        CATransaction.commit()
    }
}


@MainActor
public func getCurrentUIAnimationDuration() -> TimeInterval {
#if os(iOS)
    return UIView.inheritedAnimationDuration
#else
    // TODO: isPerformingAnimation is actially private. Move it then to PlatformView?
    if CMView.CurrentAnimation.isPerforming {
        return NSAnimationContext.current.duration
    }
    
    return 0
#endif
}


@MainActor
public extension CALayer {
    var cgImage: CGImage? {
        let ref = contents as CFTypeRef
        if CFGetTypeID(ref) == CGImage.typeID {
            let image = contents as! CGImage
            return image
        }
        
        return nil
    }
    
    
    // Resizes image contents to fill available space
    func sizeToFillImage() {
        let layerBounds = bounds
        guard layerBounds.width > 0 && layerBounds.height > 0, let image = cgImage else {
            return
        }
        
        let rect: CGRect = {
            let imageSize = CGSize(width: image.width, height: image.height)
            let imageAspect = imageSize.width / imageSize.height
            let layerAspect = layerBounds.width / layerBounds.height
            if imageAspect > layerAspect {
                let aspect = layerAspect / imageAspect
                return CGRect(origin: .init(x: -(aspect - 1) / 2, y: 0), size: .init(width: aspect, height: 1))
            }
            else {
                let aspect = imageAspect / layerAspect
                return CGRect(origin: .init(x: 0, y: -(aspect - 1) / 2), size: .init(width: 1, height: aspect))
            }
        }()
        setContentsRectAnimatedIfNeeded(rect)
    }
}


@MainActor
fileprivate extension CALayer {
    static func performAnimatedIfNeeded<V: CALayer, T>(_ value: T, on subject: V, keyPath: ReferenceWritableKeyPath<V, T>, _ keyPathString: String) {
        let animationKey = keyPathString + " key"
        // TODO: 08.09.2026: Abandon getCurrentUIAnimationDuration and use isPerformingAnimation instead. Check getCurrentUIAnimationDuration only on view frame and bound change events
        let duration = getCurrentUIAnimationDuration()
        guard duration > 0.01 else {
            CATransaction.withoutImplicitAnimations {
                subject.removeAnimation(forKey: animationKey)
                subject[keyPath: keyPath] = value
            }
            return
        }
        
        let animation = CABasicAnimation(keyPath: keyPathString)
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.repeatCount = 0
        //animation.beginTime = beginTime
        animation.duration = duration
        animation.fromValue = subject.presentation()?[keyPath: keyPath] ?? subject[keyPath: keyPath]
        
        CATransaction.withoutImplicitAnimations {
            subject[keyPath: keyPath] = value
        }
        
        animation.toValue = value
        subject.removeAnimation(forKey: animationKey)
        //subject.setValue(animation, forKey: animationKey)
        subject.add(animation, forKey: animationKey)
    }
    
    
    func performAnimatedIfNeeded<T>(_ value: T, keyPath: ReferenceWritableKeyPath<CALayer, T>, _ keyPathString: String) {
        Self.performAnimatedIfNeeded(value, on: self, keyPath: keyPath, keyPathString)
    }
}


@MainActor
fileprivate extension CAShapeLayer {
    /// Same implementation as in ``CALayer.performAnimatedIfNeeded``
    func performAnimatedIfNeeded<T>(_ value: T, keyPath: ReferenceWritableKeyPath<CAShapeLayer, T>, _ keyPathString: String) {
        Self.performAnimatedIfNeeded(value, on: self, keyPath: keyPath, keyPathString)
    }
}


@MainActor
fileprivate extension CAGradientLayer {
    /// Same implementation as in ``CALayer.performAnimatedIfNeeded``
    func performAnimatedIfNeeded<T>(_ value: T, keyPath: ReferenceWritableKeyPath<CAGradientLayer, T>, _ keyPathString: String) {
        Self.performAnimatedIfNeeded(value, on: self, keyPath: keyPath, keyPathString)
    }
}



@MainActor
public extension CALayer {
    func setFrameAnimatedIfNeeded(_ targetFrame: CGRect) {
#if false
        performAnimatedIfNeeded(targetFrame, keyPath: \.frame, "frame")
#else
        //frame = targetframe
        //setPositionAnimatedIfNeeded(targetFrame.origin)
        let anchor = anchorPoint
        let target = CGPoint(
            x: targetFrame.origin.x + targetFrame.size.width * anchor.x,
            y: targetFrame.origin.y + targetFrame.size.height * anchor.y
        )

        // Treat the frame as one update. Active animations still need per-property cancellation or retargeting.
        if CATransaction._immediateLayout && animationKeys() == nil {
            if position != target {
                position = target
            }
            if bounds.size != targetFrame.size {
                bounds.size = targetFrame.size
            }
            return
        }
        setPositionAnimatedIfNeeded(target)
        setBoundsSizeAnimatedIfNeeded(targetFrame.size)
#endif
    }
    
    
    func setCornerRadiusAnimatedIfNeeded(_ cornerRadius: CGFloat) {
        if animationKeys() == nil {
            if self.cornerRadius == cornerRadius {
                return
            }
            if CATransaction._immediateLayout {
                self.cornerRadius = cornerRadius
                return
            }
        }
        performAnimatedIfNeeded(cornerRadius, keyPath: \.cornerRadius, "cornerRadius")
    }
    
    
    func setBackgroundColorAnimatedIfNeeded(_ backgroundColor: CGColor?) {
        performAnimatedIfNeeded(backgroundColor, keyPath: \.backgroundColor, "backgroundColor")
    }
    
    
    func setBoundsAnimatedIfNeeded(_ targetBounds: CGRect) {
        if animationKeys() == nil {
            if self.bounds == targetBounds {
                return
            }
            if CATransaction._immediateLayout {
                self.bounds = targetBounds
                return
            }
        }
        performAnimatedIfNeeded(targetBounds, keyPath: \.bounds, "bounds")
    }
    
    
    func setContentsRectAnimatedIfNeeded(_ targetContentsRect: CGRect) {
        performAnimatedIfNeeded(targetContentsRect, keyPath: \.contentsRect, "contentsRect")
    }
    
    
    func setPositionAnimatedIfNeeded(_ targetPosition: CGPoint) {
        if animationKeys() == nil {
            if self.position == targetPosition {
                return
            }
            if CATransaction._immediateLayout {
                self.position = targetPosition
                return
            }
        }
        performAnimatedIfNeeded(targetPosition, keyPath: \.position, "position")
    }
    
    
    func setBoundsSizeAnimatedIfNeeded(_ targetSize: CGSize) {
        if animationKeys() == nil {
            if self.bounds.size == targetSize {
                return
            }
            if CATransaction._immediateLayout {
                self.bounds.size = targetSize
                return
            }
        }
        performAnimatedIfNeeded(targetSize, keyPath: \.bounds.size, "bounds.size")
    }
    
    
    func setTransformAnimatedIfNeeded(_ targetTransform: CATransform3D) {
        if animationKeys() == nil {
            if CATransform3DEqualToTransform(transform, targetTransform) {
                return
            }
            if CATransaction._immediateLayout {
                self.transform = targetTransform
                return
            }
        }
        performAnimatedIfNeeded(targetTransform, keyPath: \.transform, "transform")
    }
    
    
    func setOpacityAnimatedIfNeeded(_ targetOpacity: Float) {
        performAnimatedIfNeeded(targetOpacity, keyPath: \.opacity, "opacity")
    }
    
}


@MainActor
public extension CAShapeLayer {
    func setPathAnimatedIfNeeded(_ targetPath: CGPath?) {
        if CATransaction._immediateLayout && animationKeys() == nil {
            path = targetPath
            return
        }
        performAnimatedIfNeeded(targetPath, keyPath: \.path, "path")
    }
    
    
    func setFillColorAnimatedIfNeeded(_ fillColor: CGColor?) {
        performAnimatedIfNeeded(fillColor, keyPath: \.fillColor, "fillColor")
    }
    
}


@MainActor
public extension CAGradientLayer {
    func setLocationsAnimatedIfNeeded(_ locations: [NSNumber]?) {
        performAnimatedIfNeeded(locations, keyPath: \.locations, "locations")
    }
}
