//
//  PoseDetector.swift
//  DetectApp
//
//  Created by Chih-Wei Chang on 2026/12/8.
//

import Foundation
import CoreML
import CoreImage
import CoreVideo
import CoreGraphics

enum PoseDetectorError: Error {
    case modelNotFound
    case invalidModelInput
    case invalidModelOutput
    case pixelBufferCreationFailed
}

final class PoseDetector {

    private let model: MLModel
    private let context = CIContext()

    private let inputName: String
    private let inputWidth: Int
    private let inputHeight: Int

    var confidenceThreshold: Float = 0.35

    init() throws {

        guard let modelURL = Bundle.main.url(
            forResource: "yolo26n-pose",
            withExtension: "mlmodelc"
        ) else {
            throw PoseDetectorError.modelNotFound
        }

        let config = MLModelConfiguration()
        config.computeUnits = .all

        model = try MLModel(
            contentsOf: modelURL,
            configuration: config
        )

        guard let input = model.modelDescription
            .inputDescriptionsByName.first(
                where: { $0.value.type == .image }
            ),
            let constraint = input.value.imageConstraint
        else {
            throw PoseDetectorError.invalidModelInput
        }

        inputName = input.key
        inputWidth = constraint.pixelsWide
        inputHeight = constraint.pixelsHigh

        print("Model loaded")
        print("Input:", inputName)
        print("Size:", inputWidth, inputHeight)

        for (name, description) in
            model.modelDescription.outputDescriptionsByName {

            print("Output:", name)
            print(
                "Shape:",
                description.multiArrayConstraint?.shape ?? []
            )
        }
    }

    func detect(
        pixelBuffer: CVPixelBuffer
    ) throws -> [HumanPose] {

        let originalWidth =
            CGFloat(CVPixelBufferGetWidth(pixelBuffer))

        let originalHeight =
            CGFloat(CVPixelBufferGetHeight(pixelBuffer))

        let targetWidth = CGFloat(inputWidth)
        let targetHeight = CGFloat(inputHeight)

        let scale = min(
            targetWidth / originalWidth,
            targetHeight / originalHeight
        )

        let scaledWidth = originalWidth * scale
        let scaledHeight = originalHeight * scale

        let padX = (targetWidth - scaledWidth) / 2
        let padY = (targetHeight - scaledHeight) / 2

        let source = CIImage(cvPixelBuffer: pixelBuffer)

        let resized = source
            .transformed(
                by: CGAffineTransform(
                    scaleX: scale,
                    y: scale
                )
            )
            .transformed(
                by: CGAffineTransform(
                    translationX: padX,
                    y: padY
                )
            )

        let bounds = CGRect(
            x: 0,
            y: 0,
            width: targetWidth,
            height: targetHeight
        )

        let background = CIImage(
            color: CIColor(
                red: 114.0 / 255.0,
                green: 114.0 / 255.0,
                blue: 114.0 / 255.0
            )
        ).cropped(to: bounds)

        let letterboxed = resized
            .composited(over: background)
            .cropped(to: bounds)

        var modelBuffer: CVPixelBuffer?

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            inputWidth,
            inputHeight,
            kCVPixelFormatType_32BGRA,
            [
                kCVPixelBufferIOSurfacePropertiesKey: [:]
            ] as CFDictionary,
            &modelBuffer
        )

        guard status == kCVReturnSuccess,
              let modelBuffer = modelBuffer else {
            throw PoseDetectorError.pixelBufferCreationFailed
        }

        context.render(
            letterboxed,
            to: modelBuffer,
            bounds: bounds,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )

        let input = try MLDictionaryFeatureProvider(
            dictionary: [
                inputName: MLFeatureValue(
                    pixelBuffer: modelBuffer
                )
            ]
        )

        // Execute YOLO inference.
        let output = try model.prediction(from: input)

        // Do not hard-code the generated output name.
        let arrays = output.featureNames.compactMap {
            output.featureValue(for: $0)?.multiArrayValue
        }

        guard let tensor = arrays.first(where: {
            let shape = $0.shape.map { $0.intValue }

            return shape.count == 3 &&
                   shape[0] == 1 &&
                   shape[2] == 57
        }) else {
            throw PoseDetectorError.invalidModelOutput
        }

        return parseOutput(
            tensor,
            scale: scale,
            padX: padX,
            padY: padY,
            originalWidth: originalWidth,
            originalHeight: originalHeight
        )
    }

    private func parseOutput(
        _ tensor: MLMultiArray,
        scale: CGFloat,
        padX: CGFloat,
        padY: CGFloat,
        originalWidth: CGFloat,
        originalHeight: CGFloat
    ) -> [HumanPose] {

        let shape = tensor.shape.map { $0.intValue }

        let detectionCount = shape[1]

        var poses: [HumanPose] = []

        // Read using multidimensional indexing to
        // respect the MLMultiArray's actual strides.
        func value(_ row: Int, _ column: Int) -> Float {
            tensor[
                [0, NSNumber(value: row),
                 NSNumber(value: column)]
            ].floatValue
        }

        func normalizeX(_ x: Float) -> Float {
            Float(
                (CGFloat(x) - padX) /
                scale / originalWidth
            )
        }

        func normalizeY(_ y: Float) -> Float {
            Float(
                (CGFloat(y) - padY) /
                scale / originalHeight
            )
        }

        for row in 0..<detectionCount {

            let score = value(row, 4)

            guard score >= confidenceThreshold else {
                continue
            }

            let classID = value(row, 5)

            // Class 0 is person for standard COCO pose.
            guard classID == 0 else {
                continue
            }

            let x1 = normalizeX(value(row, 0))
            let y1 = normalizeY(value(row, 1))
            let x2 = normalizeX(value(row, 2))
            let y2 = normalizeY(value(row, 3))

            let box = CGRect(
                x: CGFloat(x1),
                y: CGFloat(y1),
                width: CGFloat(x2 - x1),
                height: CGFloat(y2 - y1)
            )

            var keypoints: [PoseKeypoint] = []

            for index in 0..<17 {

                let offset = 6 + index * 3

                let x = normalizeX(
                    value(row, offset)
                )

                let y = normalizeY(
                    value(row, offset + 1)
                )

                let confidence = value(
                    row, offset + 2
                )

                keypoints.append(
                    PoseKeypoint(
                        x: x,
                        y: y,
                        confidence: confidence
                    )
                )
            }

            poses.append(
                HumanPose(
                    boundingBox: box,
                    confidence: score,
                    keypoints: keypoints
                )
            )
        }

        return poses
    }
}
