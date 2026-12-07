import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:vehiclemanager/core/theme/app_colors.dart';

class VehiclePhotoField extends StatelessWidget {
  final Uint8List? photoBytes;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  const VehiclePhotoField({
    super.key,
    required this.photoBytes,
    required this.onSelect,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vehicle Photo (Optional)',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 160,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onSelect,
              child: photoBytes == null
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 32,
                          color: AppColors.textHint,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Choose from photos',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(photoBytes!, fit: BoxFit.cover),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: IconButton.filledTonal(
                            tooltip: 'Remove vehicle photo',
                            onPressed: onRemove,
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                        const Positioned(
                          left: 12,
                          bottom: 12,
                          child: Text(
                            'Tap to change photo',
                            style: TextStyle(
                              color: Colors.white,
                              shadows: [Shadow(blurRadius: 4)],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
