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
    public var location: CGPoint = .zero
#if os(macOS)
    var id: UInt64
    init(id: UInt64) {
        self.id = id
    }
#elseif os(iOS)
    weak let touch: UITouch?
    
    init(touch: UITouch) {
        self.touch = touch
    }
#endif
}


extension PlatformView {
#if os(macOS)
    func getTouch(for event: NSEvent) -> CMTouchRecord {
        var location = convert(event.locationInWindow, to: nil)
        if isFlipped == false {
            location.y = frame.height - location.y
        }
        
        let id = event.uniqueID
        if let record = touchCollection.first(where: { $0.id == id }) {
            record.location = location
            return record
        }
        
        print("Create new touch with id \(id)")
        let record = CMTouchRecord(id: id)
        record.location = location
        touchCollection.append(record)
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
        
        let record = CMTouchRecord(touch: touch)
        record.location = location
        touchCollection.append(record)
        return record
    }
#endif
}


public extension PlatformView {
#if os(macOS)
    
    override func mouseDown(with event: NSEvent) {
        withCurrentAppearance {
            let record = getTouch(for: event)
            platformTouchDown(record)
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
            for touch in touches {
                let record = getTouch(for: touch)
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
