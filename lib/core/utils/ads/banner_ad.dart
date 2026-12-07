import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:vehiclemanager/core/utils/ads/ad_ids.dart';
import 'package:vehiclemanager/core/utils/ads/ads_manager.dart';
import 'package:vehiclemanager/core/utils/ads/request_ads.dart';

class BannerAdvert extends StatefulWidget {
  const BannerAdvert({super.key});

  @override
  State<BannerAdvert> createState() => _BannerAdvertState();
}

class _BannerAdvertState extends State<BannerAdvert> {
  BannerAd? _bannerAd;

  AdsManager get _adsManager => AdsManager();

  void loadAd() {
    if (!mounted || _adsManager.isPro || _bannerAd != null) return;

    final banner = BannerAd(
      adUnitId: AdIds.bannerAdId,
      request: requestAd(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || _adsManager.isPro) {
            ad.dispose();
            if (identical(_bannerAd, ad)) _bannerAd = null;
            return;
          }
          if (mounted) setState(() {});
        },
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
          if (identical(_bannerAd, ad)) {
            _bannerAd = null;
            if (mounted) setState(() {});
          }
        },
      ),
    );
    _bannerAd = banner;
    banner.load();
  }

  void _onEntitlementChanged() {
    if (_adsManager.isPro) {
      _bannerAd?.dispose();
      _bannerAd = null;
    } else if (_adsManager.isPlatformSupported) {
      loadAd();
    }
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _adsManager.addListener(_onEntitlementChanged);
    if (_adsManager.isPlatformSupported && !_adsManager.isPro) {
      loadAd();
    }
  }

  @override
  void dispose() {
    _adsManager.removeListener(_onEntitlementChanged);
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_adsManager.isPlatformSupported || _adsManager.isPro) {
      return const SizedBox.shrink();
    }

    return _bannerAd != null
        ? SizedBox(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          )
        : const SizedBox();
  }
}
