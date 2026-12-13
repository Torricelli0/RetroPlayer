//
//  Item.swift
//  RetroPlayer
//
//  Created by mac on 2026/12/13.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
