//
//  SkeletonView.swift
//  DetectApp
//
//  Created by Chih-Wei Chang on 2026/12/8.
//

import SwiftUI

struct SkeletonView: View {

    let frame: PoseFrame

    var keypointThreshold: Float = 0.4
    var showBoundingBox = true
    var showJointIndex = false

    var body: some View {

        Canvas { context, size in

            guard frame.imageSize.width > 0,
                  frame.imageSize.height > 0 else {
                return
            }

            let scale = max(
                size.width / frame.imageSize.width,
                size.height / frame.imageSize.height
            )

            let imageWidth =
                frame.imageSize.width * scale

            let imageHeight =
                frame.imageSize.height * scale

            let offsetX =
                (size.width - imageWidth) / 2

            let offsetY =
                (size.height - imageHeight) / 2

            func mapPoint(
                _ keypoint: PoseKeypoint
            ) -> CGPoint {

                CGPoint(
                    x: CGFloat(keypoint.x) *
                       imageWidth + offsetX,

                    y: CGFloat(keypoint.y) *
                       imageHeight + offsetY
                )
            }

            for pose in frame.poses {

                // Draw the bounding box.
                if showBoundingBox {

                    let box = CGRect(
                        x: pose.boundingBox.minX *
                           imageWidth + offsetX,

                        y: pose.boundingBox.minY *
                           imageHeight + offsetY,

                        width: pose.boundingBox.width *
                               imageWidth,

                        height: pose.boundingBox.height *
                                imageHeight
                    )

                    context.stroke(
                        Path(box),
                        with: .color(.cyan),
                        lineWidth: 2
                    )

                    let label = String(
                        format: "Person %.0f%%",
                        pose.confidence * 100
                    )

                    context.draw(
                        Text(label)
                            .font(.system(size: 13))
                            .foregroundColor(.cyan),

                        at: CGPoint(
                            x: box.minX,
                            y: box.minY - 15
                        ),

                        anchor: .leading
                    )
                }

                // Draw skeleton connections.
                for (start, end) in skeletonConnections {

                    guard start < pose.keypoints.count,
                          end < pose.keypoints.count else {
                        continue
                    }

                    let a = pose.keypoints[start]
                    let b = pose.keypoints[end]

                    guard a.confidence >= keypointThreshold,
                          b.confidence >= keypointThreshold
                    else {
                        continue
                    }

                    var path = Path()

                    path.move(to: mapPoint(a))
                    path.addLine(to: mapPoint(b))

                    context.stroke(
                        path,
                        with: .color(.green),
                        style: StrokeStyle(
                            lineWidth: 3,
                            lineCap: .round
                        )
                    )
                }

                // Draw individual joints.
                for (index, keypoint) in
                    pose.keypoints.enumerated() {

                    guard keypoint.confidence >=
                          keypointThreshold else {
                        continue
                    }

                    let point = mapPoint(keypoint)

                    let circle = CGRect(
                        x: point.x - 4,
                        y: point.y - 4,
                        width: 8,
                        height: 8
                    )

                    context.fill(
                        Path(ellipseIn: circle),
                        with: .color(.yellow)
                    )

                    if showJointIndex {
                        context.draw(
                            Text("\(index)")
                                .font(.system(size: 10))
                                .foregroundColor(.white),

                            at: CGPoint(
                                x: point.x + 10,
                                y: point.y - 10
                            )
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}
