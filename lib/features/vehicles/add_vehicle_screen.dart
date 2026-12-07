import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vehiclemanager/core/theme/app_colors.dart';
import 'package:vehiclemanager/core/utils/ads/ads_manager.dart';
import 'package:vehiclemanager/core/utils/ads/banner_ad.dart';
import 'package:vehiclemanager/core/utils/date_utils.dart';
import '../../data/models/vehicle_model.dart';
import '../../data/repositories/vehicle_repository.dart';
import 'vehicle_controller.dart';
import 'vehicle_photo_field.dart';
import 'vehicle_photo_service.dart';

class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _mileageController = TextEditingController();
  String _selectedType = 'Motorcycle';
  DateTime? _insuranceExpiryDate;
  Uint8List? _photoBytes;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _mileageController.dispose();
    super.dispose();
  }

  Future<void> _saveVehicle() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final vehicleController = Provider.of<VehicleController>(
      context,
      listen: false,
    );
    final vehicle = VehicleModel(
      id: vehicleController.getNextId(),
      name: _nameController.text.trim(),
      brand: _brandController.text.trim(),
      model: _modelController.text.trim(),
      currentMileage: int.parse(_mileageController.text),
      type: _selectedType,
      insuranceExpiryDate: _insuranceExpiryDate,
      photoBytes: _photoBytes,
    );
    try {
      await vehicleController.addVehicle(vehicle);
      if (!mounted) return;
      await AdsManager().showInterstitialAd();
      if (!mounted) return;
      context.pop();
    } on DuplicateVehicleException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _selectType(String type) {
    setState(() {
      _selectedType = type;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Add Vehicle',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildVehicleTypeSelector(),
              const SizedBox(height: 24),
              _buildTextField(
                'Vehicle Name',
                'e.g., My Bike',
                _nameController,
                validator: _validateVehicleName,
              ),
              const SizedBox(height: 16),
              _buildTextField('Brand', 'e.g., Honda', _brandController),
              const SizedBox(height: 16),
              _buildTextField('Model', 'e.g., CB150R', _modelController),
              const SizedBox(height: 16),
              _buildTextField(
                'Current Mileage',
                '12450',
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
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveVehicle,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Save Vehicle',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          const BannerAdvert(),
        ],
      ),
    );
  }

  Widget _buildVehicleTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Vehicle Type',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _selectType('Motorcycle'),
                child: _buildTypeChip(
                  'Motorcycle',
                  Icons.motorcycle,
                  _selectedType == 'Motorcycle',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => _selectType('Car'),
                child: _buildTypeChip(
                  'Car',
                  Icons.directions_car,
                  _selectedType == 'Car',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => _selectType('Scooter'),
                child: _buildTypeChip(
                  'Scooter',
                  Icons.electric_scooter,
                  _selectedType == 'Scooter',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTypeChip(String label, IconData icon, bool isSelected) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? Colors.transparent
              : AppColors.textHint.withOpacity(0.3),
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
    String label,
    String hint,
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
            fontSize: 14,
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
            hintText: hint,
            hintStyle: TextStyle(color: AppColors.textHint),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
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
        Text(
          'Insurance Expiry (Optional)',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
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
