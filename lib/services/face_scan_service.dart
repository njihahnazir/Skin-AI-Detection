import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class SkinTypePrediction {
  final String skinType;
  final double confidence;
  final Map<String, double> probabilities;

  const SkinTypePrediction({
    required this.skinType,
    required this.confidence,
    required this.probabilities,
  });
}

class FaceScanService {
  static const String _modelAsset = 'assets/models/skinai_skin_type_v2.onnx';

  static const List<String> _classNames = [
    'Combination',
    'Dry',
    'Normal',
    'Oily',
  ];

  static const List<double> _mean = [0.485, 0.456, 0.406];

  static const List<double> _std = [0.229, 0.224, 0.225];

  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableLandmarks: false,
      enableContours: false,
      enableClassification: false,
    ),
  );

  final OnnxRuntime _ort = OnnxRuntime();

  OrtSession? _session;

  // Load the ONNX model once and reuse the session.
  Future<OrtSession> _getSession() async {
    if (_session != null) {
      return _session!;
    }

    final session = await _ort.createSessionFromAsset(_modelAsset);

    if (!session.inputNames.contains('input')) {
      await session.close();
      throw Exception('Model input named "input" was not found.');
    }

    if (!session.outputNames.contains('probabilities')) {
      await session.close();
      throw Exception('Model output "probabilities" was not found.');
    }

    _session = session;
    return session;
  }

  // Detect faces and return their boundaries.
  Future<List<Face>> detectFaces(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return await _faceDetector.processImage(inputImage);
  }

  // Crop the detected face from the original image.
  Future<String> cropFaceImage(String imagePath, Face face) async {
    final bytes = await File(imagePath).readAsBytes();
    final originalImage = img.decodeImage(bytes);

    if (originalImage == null) {
      throw Exception('Unable to decode captured image.');
    }

    final box = face.boundingBox;

    final extraWidth = box.width * 0.30;
    final extraHeight = box.height * 0.40;

    final left = (box.left - extraWidth).floor().clamp(
      0,
      originalImage.width - 1,
    );

    final top = (box.top - extraHeight).floor().clamp(
      0,
      originalImage.height - 1,
    );

    final right = (box.right + extraWidth).ceil().clamp(
      left + 1,
      originalImage.width,
    );

    final bottom = (box.bottom + extraHeight).ceil().clamp(
      top + 1,
      originalImage.height,
    );

    final croppedImage = img.copyCrop(
      originalImage,
      x: left,
      y: top,
      width: right - left,
      height: bottom - top,
    );

    final appDirectory = await getApplicationDocumentsDirectory();
    final scanDirectory = Directory('${appDirectory.path}/skin_scans');

    if (!await scanDirectory.exists()) {
      await scanDirectory.create(recursive: true);
    }

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final croppedPath = '${scanDirectory.path}/face_crop_$timestamp.jpg';

    final croppedBytes = img.encodeJpg(croppedImage, quality: 90);

    await File(croppedPath).writeAsBytes(croppedBytes);

    return croppedPath;
  }

  // Convert the cropped face into the model's NCHW Float32 input.
  Future<Float32List> _prepareImage(String imagePath) async {
    final bytes = await File(imagePath).readAsBytes();
    final decodedImage = img.decodeImage(bytes);

    if (decodedImage == null) {
      throw Exception('Unable to decode face image for analysis.');
    }

    final resizedImage = img.copyResize(decodedImage, width: 224, height: 224);

    const imageSize = 224 * 224;

    final input = Float32List(3 * imageSize);

    for (int y = 0; y < 224; y++) {
      for (int x = 0; x < 224; x++) {
        final pixel = resizedImage.getPixel(x, y);

        final red = pixel.r.toDouble() / 255.0;
        final green = pixel.g.toDouble() / 255.0;
        final blue = pixel.b.toDouble() / 255.0;

        final pixelIndex = y * 224 + x;

        // RGB channels in CHW order, normalized using ImageNet values.
        input[pixelIndex] = (red - _mean[0]) / _std[0];

        input[imageSize + pixelIndex] = (green - _mean[1]) / _std[1];

        input[(2 * imageSize) + pixelIndex] = (blue - _mean[2]) / _std[2];
      }
    }

    return input;
  }

  // Run the SkinAI V2 skin-type classifier.
  Future<SkinTypePrediction> predictSkinType(String imagePath) async {
    final session = await _getSession();
    final imageData = await _prepareImage(imagePath);

    final inputTensor = await OrtValue.fromList(imageData, [1, 3, 224, 224]);

    Map<String, OrtValue>? outputs;

    try {
      outputs = await session.run({'input': inputTensor});

      final outputTensor = outputs['probabilities'];

      if (outputTensor == null) {
        throw Exception('Model did not return probabilities.');
      }

      final rawOutput = await outputTensor.asFlattenedList();

      if (rawOutput.length != _classNames.length) {
        throw Exception('Unexpected model output size: ${rawOutput.length}');
      }

      final probabilities = rawOutput
          .map((value) => (value as num).toDouble())
          .toList();

      int bestIndex = 0;

      for (int i = 1; i < probabilities.length; i++) {
        if (probabilities[i] > probabilities[bestIndex]) {
          bestIndex = i;
        }
      }

      final probabilityMap = <String, double>{};

      for (int i = 0; i < _classNames.length; i++) {
        probabilityMap[_classNames[i]] = probabilities[i] * 100;
      }

      return SkinTypePrediction(
        skinType: _classNames[bestIndex],
        confidence: probabilities[bestIndex] * 100,
        probabilities: probabilityMap,
      );
    } finally {
      await inputTensor.dispose();

      if (outputs != null) {
        for (final tensor in outputs.values) {
          await tensor.dispose();
        }
      }
    }
  }

  // Save the original captured image.
  Future<String> saveScanImage(String sourcePath) async {
    final appDirectory = await getApplicationDocumentsDirectory();

    final scanDirectory = Directory('${appDirectory.path}/skin_scans');

    if (!await scanDirectory.exists()) {
      await scanDirectory.create(recursive: true);
    }

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final savedPath = '${scanDirectory.path}/skin_scan_$timestamp.jpg';

    await File(sourcePath).copy(savedPath);

    return savedPath;
  }

  Future<void> dispose() async {
    await _faceDetector.close();

    if (_session != null) {
      await _session!.close();
      _session = null;
    }
  }
}
