import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vehiclemanager/core/theme/app_colors.dart';
import 'package:vehiclemanager/core/utils/date_utils.dart';
import 'package:vehiclemanager/features/vehicles/vehicle_controller.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/vehicle_repository.dart';
import 'vehicle_photo_field.dart';
import 'vehicle_photo_service.dart';

class EditVehicleScreen extends StatefulWidget {
  final int vehicleId;

  const EditVehicleScreen({super.key, required this.vehicleId});

  @override
  State<EditVehicleScreen> createState() => _EditVehicleScreenState();
}

class _EditVehicleScreenState extends State<EditVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _mileageController = TextEditingController();
  String _selectedType = 'Motorcycle';
  VehicleModel? _vehicle;
  DateTime? _insuranceExpiryDate;
  Uint8List? _photoBytes;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final controller = Provider.of<VehicleController>(context, listen: false);
      final vehicle = controller.getVehicleById(widget.vehicleId);
      if (vehicle != null) {
        _vehicle = vehicle;
        _nameController.text = vehicle.name;
        _brandController.text = vehicle.brand;
        _modelController.text = vehicle.model;
        _mileageController.text = vehicle.currentMileage.toString();
        _selectedType = vehicle.type;
        _insuranceExpiryDate = vehicle.insuranceExpiryDate;
        _photoBytes = vehicle.photoBytes;
      }
      _loaded = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _mileageController.dispose();
    super.dispose();
  }

  Future<void> _saveVehicle() async {
    if (_vehicle == null || !_formKey.currentState!.validate()) return;

    final controller = Provider.of<VehicleController>(context, listen: false);
    final updated = _vehicle!.copyWith(
      name: _nameController.text.trim(),
      brand: _brandController.text.trim(),
      model: _modelController.text.trim(),
      currentMileage: int.parse(_mileageController.text),
      type: _selectedType,
      insuranceExpiryDate: _insuranceExpiryDate,
      clearInsuranceExpiryDate: _insuranceExpiryDate == null,
      photoBytes: _photoBytes,
      clearPhoto: _photoBytes == null,
    );
    try {
      await controller.updateVehicle(updated);
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Vehicle updated successfully')),
      );
    } on DuplicateVehicleException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        title: Text(
          'Edit Vehicle',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _loaded && _vehicle == null
          ? const Center(child: Text('Vehicle not found'))
          : _loaded
          ? Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vehicle Type',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: ['Motorcycle', 'Car', 'Scooter'].map((type) {
                        final selected = _selectedType == type;
                        return ChoiceChip(
                          label: Text(type),
                          selected: selected,
                          onSelected: (v) =>
                              setState(() => _selectedType = type),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      'Vehicle Name',
                      _nameController,
                      validator: _validateVehicleName,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField('Brand', _brandController),
                    const SizedBox(height: 16),
                    _buildTextField('Model', _modelController),
                    const SizedBox(height: 16),
                    _buildTextField(
                      'Current Mileage',
                      _mileageController,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    _buildInsuranceExpiryPicker(),
                    const SizedBox(height: 24),
                    VehiclePhotoField(
                      photoBytes: _photoBytes,
                      onSelect: _pickPhoto,
                      onRemove: () => setState(() => _photoBytes = null),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _saveVehicle,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator:
              validator ??
              (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter $label';
                }
                if (keyboardType == TextInputType.number) {
                  final mileage = int.tryParse(value);
                  if (mileage == null || mileage < 0) {
                    return 'Please enter a non-negative whole number';
                  }
                }
                return null;
              },
          decoration: InputDecoration(
            hintText: label,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInsuranceExpiryPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Insurance Expiry (Optional)',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _selectInsuranceExpiryDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  _insuranceExpiryDate == null
                      ? 'Select date'
                      : DateUtil.formatDate(_insuranceExpiryDate!),
                ),
              ),
            ),
            if (_insuranceExpiryDate != null)
              IconButton(
                tooltip: 'Clear insurance expiry',
                onPressed: () => setState(() => _insuranceExpiryDate = null),
                icon: const Icon(Icons.clear),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _selectInsuranceExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _insuranceExpiryDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 20),
    );
    if (picked != null && mounted) {
      setState(() => _insuranceExpiryDate = picked);
    }
  }

  String? _validateVehicleName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter Vehicle Name';

    final brand = _brandController.text.trim();
    final model = _modelController.text.trim();
    if (brand.isEmpty || model.isEmpty) return null;

    final controller = Provider.of<VehicleController>(context, listen: false);
    if (controller.hasDuplicateVehicle(
      name: name,
      brand: brand,
      model: model,
      type: _selectedType,
      excludingVehicleId: _vehicle?.id,
    )) {
      return 'A vehicle with these details already exists';
    }
    return null;
  }

  Future<void> _pickPhoto() async {
    try {
      final bytes = await VehiclePhotoService.pickFromGallery();
      if (bytes != null && mounted) {
        setState(() => _photoBytes = bytes);
      }
    } on PlatformException catch (error) {
      _showPhotoError(error.message ?? error.code);
    } on Exception catch (error) {
      _showPhotoError(error.toString());
    }
  }

  void _showPhotoError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not select vehicle photo: $message')),
    );
  }
}
