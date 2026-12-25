part of '../funds.dart';

/// Simulated checkout sheet shown in place of the store payment sheet while
/// the debug-only test purchase flow is active. Its single job is informed
/// consent: show what would be "bought", that no real charge happens and how
/// long the test access lasts.
class TestPurchaseSheet extends StatefulWidget {
  const TestPurchaseSheet({
    super.key,
    required this.planType,
    required this.billingOption,
    required this.onConfirmed,
    this.price,
  });

  /// 'plus' | 'pro' | 'ultra'.
  final String planType;

  /// 'monthly' | 'annual'.
  final String billingOption;

  /// Formatted store price when available; null on emulators without store
  /// access.
  final String? price;

  /// Runs the simulated purchase (calls the Fulcrum test grant).
  final Future<bool> Function() onConfirmed;

  @override
  State<TestPurchaseSheet> createState() => _TestPurchaseSheetState();
}

class _TestPurchaseSheetState extends State<TestPurchaseSheet> {
  bool _isSubmitting = false;

  Future<void> _confirm() async {
    if (_isSubmitting) return;
    CortexHaptics.lightImpact();
    setState(() => _isSubmitting = true);
    await widget.onConfirmed();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;

    final planDisplayName = widget.planType.capitalize();
    final billingName = widget.billingOption == 'annual'
        ? localizations.annual
        : localizations.monthly;
    final fullPlanName = "$planDisplayName $billingName";
    final durationText = localizations
        .testDurationMinutes(FundsBackend.testGrantDurationMinutes);

    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      padding: EdgeInsets.fromLTRB(
          screenWidth * 0.06,
          screenHeight * 0.015,
          screenWidth * 0.06,
          screenHeight * 0.02 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: screenWidth * 0.12,
              height: screenWidth * 0.012,
              decoration: BoxDecoration(
                color: AppColors.primaryColor.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(screenWidth * 0.02),
              ),
            ),
          ),
          SizedBox(height: screenHeight * 0.02),
          _buildTitleRow(context, localizations, screenWidth),
          SizedBox(height: screenHeight * 0.025),
          _buildPlanRow(context, localizations, screenWidth, fullPlanName),
          SizedBox(height: screenHeight * 0.02),
          Text(
            localizations.testPurchaseNotice(fullPlanName, durationText),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: screenWidth * 0.034,
              height: 1.4,
              color: AppColors.primaryColor.inverted.withValues(alpha: 0.8),
            ),
          ),
          SizedBox(height: screenHeight * 0.03),
          _buildConfirmButton(context, localizations, screenWidth, screenHeight),
          SizedBox(height: screenHeight * 0.01),
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: Text(
              localizations.cancel,
              style: TextStyle(
                color: AppColors.primaryColor.inverted.withValues(alpha: 0.7),
                fontSize: screenWidth * 0.035,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleRow(
      BuildContext context, AppLocalizations localizations, double screenWidth) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            localizations.testPurchaseTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: screenWidth * 0.05,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryColor.inverted,
            ),
          ),
        ),
        SizedBox(width: screenWidth * 0.02),
        Container(
          padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.02, vertical: screenWidth * 0.006),
          decoration: BoxDecoration(
            color: AppColors.primaryColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(screenWidth * 0.02),
            border: Border.all(
                color: AppColors.primaryColor.withValues(alpha: 0.5)),
          ),
          child: Text(
            localizations.testPurchaseBadge,
            style: TextStyle(
              fontSize: screenWidth * 0.022,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: AppColors.primaryColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlanRow(BuildContext context, AppLocalizations localizations,
      double screenWidth, String fullPlanName) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.04, vertical: screenWidth * 0.035),
      decoration: BoxDecoration(
        color: AppColors.primaryColor.inverted.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              fullPlanName,
              style: TextStyle(
                fontSize: screenWidth * 0.042,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryColor.inverted,
              ),
            ),
          ),
          if (widget.price != null) ...[
            SizedBox(width: screenWidth * 0.03),
            Text(
              widget.price!,
              style: TextStyle(
                fontSize: screenWidth * 0.042,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryColor.inverted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConfirmButton(BuildContext context,
      AppLocalizations localizations, double screenWidth, double screenHeight) {
    return ElevatedButton(
      onPressed: _isSubmitting ? null : _confirm,
      style: ElevatedButton.styleFrom(
        foregroundColor: AppColors.primaryColor,
        backgroundColor: AppColors.primaryColor.inverted,
        disabledBackgroundColor:
            AppColors.primaryColor.inverted.withValues(alpha: 0.6),
        disabledForegroundColor:
            AppColors.primaryColor.withValues(alpha: 0.6),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        padding: EdgeInsets.symmetric(vertical: screenHeight * 0.018),
        minimumSize: Size(double.infinity, screenHeight * 0.055),
      ),
      child: _isSubmitting
          ? SizedBox(
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              child: ActionShimmer(color: AppColors.primaryColor),
            )
          : Text(
              localizations.testPurchaseConfirm,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: screenWidth * 0.04,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }
}
