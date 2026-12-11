//
//  CameraPreview.swift
//  DetectApp
//
//  Created by Chih-Wei Chang on 2026/12/8.
//

import SwiftUI
import AVFoundation
import UIKit

final class CameraPreviewView: UIView {

    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        configureOrientation()
    }

    func configureOrientation() {

        if let connection = previewLayer.connection,
           connection.isVideoRotationAngleSupported(90) {

            connection.videoRotationAngle = 90
        }
    }
}

struct CameraPreview: UIViewRepresentable {

    let session: AVCaptureSession

    func makeUIView(
        context: Context
    ) -> CameraPreviewView {

        let view = CameraPreviewView()

        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        view.configureOrientation()

        return view
    }

    func updateUIView(
        _ uiView: CameraPreviewView,
        context: Context
    ) {
        uiView.configureOrientation()
    }
}
