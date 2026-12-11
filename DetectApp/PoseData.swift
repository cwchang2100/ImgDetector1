//
//  PoseData.swift
//  DetectApp
//
//  Created by Chih-Wei Chang on 2026/12/7.
//

import Foundation
import CoreGraphics

struct PoseKeypoint: Sendable {
    let x: Float
    let y: Float
    let confidence: Float

    var point: CGPoint {
        CGPoint(x: CGFloat(x), y: CGFloat(y))
    }
}

struct HumanPose: Identifiable, Sendable {
    let id = UUID()

    let boundingBox: CGRect
    let confidence: Float
    let keypoints: [PoseKeypoint]
}

enum BodyJoint: Int {
    case nose = 0
    case leftEye
    case rightEye
    case leftEar
    case rightEar
    case leftShoulder
    case rightShoulder
    case leftElbow
    case rightElbow
    case leftWrist
    case rightWrist
    case leftHip
    case rightHip
    case leftKnee
    case rightKnee
    case leftAnkle
    case rightAnkle
}

let skeletonConnections: [(Int, Int)] = [
    (0, 1),
    (0, 2),
    (1, 3),
    (2, 4),

    (5, 6),

    (5, 7),
    (7, 9),

    (6, 8),
    (8, 10),

    (5, 11),
    (6, 12),
    (11, 12),

    (11, 13),
    (13, 15),

    (12, 14),
    (14, 16)
]

struct PoseFrame: Sendable {
    var poses: [HumanPose] = []
    var imageSize: CGSize = .zero
    var inferenceTime: Double = 0
}
