//
//  CameraManager.swift
//  DetectApp
//
//  Created by Chih-Wei Chang on 2026/12/8.
//

import Foundation
import AVFoundation
import Combine
import CoreVideo
import QuartzCore

final class CameraManager: NSObject,
    ObservableObject,
    AVCaptureVideoDataOutputSampleBufferDelegate,
    @unchecked Sendable {

    @Published private(set) var frame = PoseFrame()
    @Published private(set) var errorMessage = ""

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(
        label: "camera.session.queue"
    )

    private let inferenceQueue = DispatchQueue(
        label: "camera.inference.queue",
        qos: .userInitiated
    )

    private var detector: PoseDetector?
    private var configured = false

    func start() {

        switch AVCaptureDevice.authorizationStatus(
            for: .video
        ) {

        case .authorized:
            startSession()

        case .notDetermined:
            AVCaptureDevice.requestAccess(
                for: .video
            ) { [weak self] granted in

                if granted {
                    self?.startSession()
                } else {
                    self?.reportError(
                        "Camera permission denied."
                    )
                }
            }

        default:
            reportError("Camera access is unavailable.")
        }
    }

    private func startSession() {

        sessionQueue.async { [weak self] in

            guard let self = self else { return }

            do {
                if !self.configured {

                    self.detector = try PoseDetector()
                    try self.configureCamera()
                    self.configured = true
                }

                if !self.session.isRunning {
                    self.session.startRunning()
                }

            } catch {
                self.reportError(
                    String(describing: error)
                )
            }
        }
    }

    func stop() {

        sessionQueue.async { [weak self] in

            guard let self = self else { return }

            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureCamera() throws {

        session.beginConfiguration()

        defer {
            session.commitConfiguration()
        }

        session.sessionPreset = .hd1280x720

        guard let camera = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) else {
            throw CameraError.cameraUnavailable
        }

        let input = try AVCaptureDeviceInput(
            device: camera
        )

        guard session.canAddInput(input) else {
            throw CameraError.cannotAddInput
        }

        session.addInput(input)

        let output = AVCaptureVideoDataOutput()

        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String:
                kCVPixelFormatType_32BGRA
        ]

        // Avoid accumulating frames when inference
        // is slower than the camera frame rate.
        output.alwaysDiscardsLateVideoFrames = true

        guard session.canAddOutput(output) else {
            throw CameraError.cannotAddOutput
        }

        session.addOutput(output)

        output.setSampleBufferDelegate(
            self,
            queue: inferenceQueue
        )

        // Portrait orientation using the iOS 17+ API.
        if let connection = output.connection(with: .video),
           connection.isVideoRotationAngleSupported(90) {

            connection.videoRotationAngle = 90
        }
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {

        guard let pixelBuffer =
            CMSampleBufferGetImageBuffer(sampleBuffer),
            let detector = detector else {
            return
        }

        let startTime = CACurrentMediaTime()

        do {

            let poses = try detector.detect(
                pixelBuffer: pixelBuffer
            )

            let elapsed =
                CACurrentMediaTime() - startTime

            let imageSize = CGSize(
                width: CVPixelBufferGetWidth(pixelBuffer),
                height: CVPixelBufferGetHeight(pixelBuffer)
            )

            let result = PoseFrame(
                poses: poses,
                imageSize: imageSize,
                inferenceTime: elapsed
            )

            DispatchQueue.main.async { [weak self] in
                self?.frame = result
            }

        } catch {
            reportError(String(describing: error))
        }
    }

    private func reportError(_ message: String) {

        DispatchQueue.main.async { [weak self] in
            self?.errorMessage = message
        }
    }
}

enum CameraError: Error {
    case cameraUnavailable
    case cannotAddInput
    case cannotAddOutput
}
