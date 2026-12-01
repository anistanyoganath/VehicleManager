import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:vehiclemanager/core/utils/ads/ads_manager.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';

class IAPManager with ChangeNotifier {
  IAPManager._internal();
  static final IAPManager _instance = IAPManager._internal();
  factory IAPManager() => _instance;

  static const String productIdPro = 'vehicle_manager_pro';
  static const String _settingsKeyIsPro = 'isPro';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isAvailable = false;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isPro = false;
  ProductDetails? _product;
  String _statusMessage = '';

  bool get isAvailable => _isAvailable;
  bool get isLoading => _isLoading;
  bool get isPro => _isPro;
  ProductDetails? get product => _product;
  String get statusMessage => _statusMessage;

  Future<void> init() async {
    if (_isInitialized) return;
    try {
      _isAvailable = await _iap.isAvailable();
      _subscription ??= _iap.purchaseStream.listen(
        _onPurchaseUpdated,
        onDone: () {
          _subscription = null;
          _isInitialized = false;
        },
        onError: (Object error) {
          _statusMessage = 'Purchase stream error: $error';
          _isLoading = false;
          notifyListeners();
        },
      );

      await _loadProStatus();

      if (_isAvailable) {
        final response = await _iap.queryProductDetails({productIdPro});
        if (response.error != null) {
          _statusMessage = 'Could not load Pro product: ${response.error}';
        } else if (response.notFoundIDs.isNotEmpty) {
          _statusMessage = 'Product ID not found in store';
        } else {
          for (final product in response.productDetails) {
            if (product.id == productIdPro) {
              _product = product;
              break;
            }
          }
          if (_product == null) {
            _statusMessage = 'Pro product details were not returned by store';
          }
        }
      } else {
        _statusMessage = 'IAP not available on this device';
      }
      _isInitialized = true;
      notifyListeners();
    } on Exception catch (error) {
      _statusMessage = 'Could not initialize purchases: $error';
      _isInitialized = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadProStatus() async {
    final box = Hive.box(HiveService.settingsBox);
    _isPro = box.get(_settingsKeyIsPro, defaultValue: false) as bool;
    AdsManager().setPro(_isPro);
    notifyListeners();
  }

  Future<void> _saveProStatus(bool value) async {
    final box = Hive.box(HiveService.settingsBox);
    await box.put(_settingsKeyIsPro, value);
    _isPro = value;
    AdsManager().setPro(value);
    notifyListeners();
  }

  Future<void> buyPro() async {
    if (!_isAvailable || _product == null) {
      _statusMessage = 'Store unavailable or product not loaded';
      notifyListeners();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final purchaseParam = PurchaseParam(productDetails: _product!);
      final success = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
      if (!success) {
        _statusMessage = 'Purchase request failed';
        _isLoading = false;
        notifyListeners();
      }
    } on Exception catch (error) {
      _statusMessage = 'Could not start purchase: $error';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> restorePurchases() async {
    if (!_isAvailable) {
      _statusMessage = 'Store unavailable; purchases cannot be restored';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _statusMessage = 'Checking previous purchases...';
    notifyListeners();
    try {
      await _iap.restorePurchases();
      _statusMessage = 'Restore request sent to the store';
    } on Exception catch (error) {
      _statusMessage = 'Could not restore purchases: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _onPurchaseUpdated(
    List<PurchaseDetails> purchaseDetailsList,
  ) async {
    for (final purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.productID != productIdPro) continue;

      switch (purchaseDetails.status) {
        case PurchaseStatus.pending:
          _isLoading = true;
          _statusMessage = 'Purchase pending...';
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyPurchase(purchaseDetails);
          break;
        case PurchaseStatus.error:
          _statusMessage =
              'Purchase error: ${purchaseDetails.error?.message ?? 'unknown'}';
          _isLoading = false;
          break;
        case PurchaseStatus.canceled:
          _statusMessage = 'Purchase canceled';
          _isLoading = false;
          break;
      }
    }
    notifyListeners();
  }

  Future<void> _verifyPurchase(PurchaseDetails purchaseDetails) async {
    // TODO: Add real server-side purchase verification if required.
    try {
      if (purchaseDetails.pendingCompletePurchase) {
        await _iap.completePurchase(purchaseDetails);
      }
      await _saveProStatus(true);
      _statusMessage = 'Thanks for upgrading to Vehicle Manager Pro!';
    } on Exception catch (error) {
      _statusMessage = 'Could not complete purchase: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> disposeManager() async {
    await _subscription?.cancel();
    _subscription = null;
    _isInitialized = false;
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _isInitialized = false;
    super.dispose();
  }
}
