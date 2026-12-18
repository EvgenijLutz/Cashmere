//
//  PlatformViewInput.swift
//  Cashmere
//
//  Created by Evgenij Lutz on 18.12.26.
//

import CMPlatform


/// Touch record.
///
/// Can be a mouse or a touch.
public class CMTouchRecord {
    public private(set) var initialLocation: CGPoint
    public private(set) var previousLocation: CGPoint
    public var location: CGPoint {
        willSet {
            previousLocation = location
        }
    }


    init(location: CGPoint) {
        initialLocation = location
        previousLocation = location
        self.location = location
    }

#if os(iOS)
    weak var touch: UITouch?
#endif
}


extension PlatformView {
#if os(macOS)
    func getTouch(for event: NSEvent, began: Bool = false) -> CMTouchRecord {
        var location = convert(event.locationInWindow, from: nil)
        if isFlipped == false {
            location.y = frame.height - location.y
        }
        
        if began == false, let record = touchCollection.first {
            record.location = location
            return record
        }

        let record = CMTouchRecord(location: location)
        touchCollection = [record]
        return record
    }
#elseif os(iOS)
    func getTouch(for touch: UITouch) -> CMTouchRecord {
        let location = touch.location(in: self)
        
        touchCollection.removeAll { $0.touch == nil }
        if let record = touchCollection.first(where: { $0.touch == touch }) {
            record.location = location
            return record
        }
        
        let record = CMTouchRecord(location: location)
        record.touch = touch
        touchCollection.append(record)
        return record
    }
#endif
}


public extension PlatformView {
#if os(macOS)
    
    override func mouseDown(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event, began: true)
            platformTouchDown(record)
        }
    }
    
    override func mouseDragged(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event)
            platformTouchMove(record)
        }
    }


    override func mouseMoved(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event)
            platformTouchMove(record)
        }
    }
    
    override func mouseCancelled(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event)
            platformTouchCancel(record)
        }
    }
    
    override func mouseUp(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event)
            platformTouchEnd(record)
        }
    }

#elseif os(iOS)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        withCurrentAppearance {
            for touch in touches {
                let record = getTouch(for: touch)
                platformTouchDown(record)
            }
        }
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        withCurrentAppearance {
            // Update both fingers before either callback reads the pinch geometry.
            let records = touches.map { getTouch(for: $0) }
            for record in records {
                platformTouchMove(record)
            }
        }
    }
    
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        withCurrentAppearance {
            for touch in touches {
                let record = getTouch(for: touch)
                platformTouchCancel(record)
            }
        }
    }    
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        withCurrentAppearance {
            for touch in touches {
                let record = getTouch(for: touch)
                platformTouchEnd(record)
            }
        }
    }

#endif
}
