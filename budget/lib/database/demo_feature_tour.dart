/// Shared identifier contract for the 6 interactive demo feature tours.
///
/// Order MUST match `_kFeatureSlides` in `lib/pages/onBoardingPage.dart` so
/// each feature slide's `"Thử ngay"` link maps 1:1 to its tour and returns
/// back to the exact slide index.
enum DemoFeatureTour {
  voice,
  notifications,
  receipt,
  multiWallet,
  stocks,
  plugins;

  /// Slide index (`0..5`) inside Onboarding Step 1 (Features).
  int get onboardingFeatureIndex => index;

  /// Localized display label matching `ONBOARDING_COPY.md` Section 7.
  String title(bool isVi) {
    switch (this) {
      case DemoFeatureTour.voice:
        return isVi ? 'Nhập bằng giọng nói' : 'Voice entry';
      case DemoFeatureTour.notifications:
        return isVi ? 'Thông báo ngân hàng' : 'Bank alerts';
      case DemoFeatureTour.receipt:
        return isVi ? 'Quét hóa đơn' : 'Receipt scan';
      case DemoFeatureTour.multiWallet:
        return isVi ? 'Nhiều ví và chuyển tiền' : 'Wallets and transfers';
      case DemoFeatureTour.stocks:
        return isVi ? 'Ví chứng khoán' : 'Stock wallet';
      case DemoFeatureTour.plugins:
        return isVi ? 'Tiện ích mở rộng' : 'Add-ons';
    }
  }

  /// Safe lookup from a slide index (`0..5`). Returns `null` if out of range.
  static DemoFeatureTour? fromIndex(int? index) {
    if (index == null || index < 0 || index >= DemoFeatureTour.values.length) {
      return null;
    }
    return DemoFeatureTour.values[index];
  }
}
