import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class VehiclePhotoService {
  static final ImagePicker _picker = ImagePicker();

  static Future<Uint8List?> pickFromGallery() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    return image?.readAsBytes();
  }
}
