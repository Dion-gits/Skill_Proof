import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryUploadService {
  static const String _cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'rjvqpf1',
  );
  static const String _uploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'Certificate',
  );

  static bool get isConfigured =>
      _cloudName.isNotEmpty && _uploadPreset.isNotEmpty;

  Future<String> uploadImage(XFile image) async {
    return uploadImageBytes(await image.readAsBytes(), image.name);
  }

  Future<String> uploadImageBytes(Uint8List bytes, String filename) async {
    if (!isConfigured) {
      throw StateError(
        'Cloudinary is not configured. Set CLOUDINARY_CLOUD_NAME and '
        'CLOUDINARY_UPLOAD_PRESET when running the app.',
      );
    }

    final extension = filename.split('.').last.toLowerCase();
    if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
      throw const FormatException(
        'Choose a JPG, JPEG, or PNG image for this upload preset.',
      );
    }

    final uri = Uri.https(
      'api.cloudinary.com',
      '/v1_1/$_cloudName/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );

    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 60),
    );
    final responseBody = await streamedResponse.stream.bytesToString();
    final decoded = jsonDecode(responseBody);

    if (streamedResponse.statusCode < 200 ||
        streamedResponse.statusCode >= 300) {
      final errorData = decoded is Map<String, dynamic>
          ? decoded['error']
          : null;
      final error = errorData is Map<String, dynamic>
          ? errorData['message']?.toString()
          : null;
      throw Exception(error ?? 'Cloudinary could not upload this image.');
    }

    if (decoded is! Map<String, dynamic> || decoded['secure_url'] is! String) {
      throw const FormatException('Cloudinary returned an invalid image URL.');
    }

    return decoded['secure_url'] as String;
  }
}
