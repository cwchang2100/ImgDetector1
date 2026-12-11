
import SwiftUI

struct ContentView: View {

    @StateObject private var camera = CameraManager()

    @State private var running = true
    @State private var showBoundingBox = true
    @State private var showJointIndex = false

    var body: some View {

        VStack(spacing: 0) {

            Text("Pose Estimation")
                .font(.headline)
                .padding(12)

            ZStack {

                CameraPreview(
                    session: camera.session
                )

                SkeletonView(
                    frame: camera.frame,
                    keypointThreshold: 0.4,
                    showBoundingBox: showBoundingBox,
                    showJointIndex: showJointIndex
                )

                VStack {

                    HStack {

                        VStack(alignment: .leading) {

                            Text(
                                "Persons: \(camera.frame.poses.count)"
                            )

                            Text(
                                String(
                                    format: "Processing: %.1f ms",
                                    camera.frame.inferenceTime * 1000
                                )
                            )

                            Text(
                                String(
                                    format: "Potential FPS: %.1f",
                                    potentialFPS
                                )
                            )
                        }
                        .font(.system(
                            size: 13,
                            design: .monospaced
                        ))
                        .foregroundColor(.white)
                        .padding(10)
                        .background(.black.opacity(0.6))
                        .cornerRadius(8)

                        Spacer()
                    }

                    Spacer()
                }
                .padding(12)
            }
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity)
            .clipped()

            VStack(spacing: 12) {

                Toggle(
                    "Show bounding box",
                    isOn: $showBoundingBox
                )

                Toggle(
                    "Show joint indices",
                    isOn: $showJointIndex
                )

                HStack {

                    Button(running ? "Stop" : "Start") {

                        if running {
                            camera.stop()
                        } else {
                            camera.start()
                        }

                        running.toggle()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Print Skeleton") {
                        printSkeleton()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()

            if !camera.errorMessage.isEmpty {

                Text(camera.errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding()
            }
        }
        .onAppear {
            running = true
            camera.start()
        }
        .onDisappear {
            camera.stop()
        }
    }

    private var potentialFPS: Double {

        let time = camera.frame.inferenceTime

        return time > 0 ? 1.0 / time : 0
    }

    private func printSkeleton() {

        for (index, pose) in
            camera.frame.poses.enumerated() {

            print("Person:", index)
            print("Confidence:", pose.confidence)

            for (jointIndex, joint) in
                pose.keypoints.enumerated() {

                print(
                    "Joint \(jointIndex):",
                    "x=\(joint.x)",
                    "y=\(joint.y)",
                    "confidence=\(joint.confidence)"
                )
            }
        }
    }
}

#Preview {
    ContentView()
}

//#Playground {
//    _ = 1 + 2
//}
