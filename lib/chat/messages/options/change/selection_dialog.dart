part of '../change.dart';

// ===========================================================================
// SECTION: UI Widget (Unchanged)
// ===========================================================================

class _ModelSelectionDialogContent extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> items;
  final String initialSelection;
  final ValueChanged<String> onSelectionChanged;

  const _ModelSelectionDialogContent({
    required this.title,
    required this.items,
    required this.initialSelection,
    required this.onSelectionChanged,
  });

  @override
  State<_ModelSelectionDialogContent> createState() =>
      _ModelSelectionDialogContentState();
}

class _ModelSelectionDialogContentState
    extends State<_ModelSelectionDialogContent> {
  late String _selectedCode;

  @override
  void initState() {
    super.initState();
    _selectedCode = widget.initialSelection;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.sizeOf(context);
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    return Center(
      child: Material(
        color: CortexGlass.dialog,
        shape: CortexGlass.shape,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: screenHeight * _UIFactors.verticalSpacingFactor),
              SvgPicture.asset(
                'assets/icons/variant.svg',
                width: CortexDesign.iconSmall,
                height: CortexDesign.iconSmall,
                colorFilter: ColorFilter.mode(
                    AppColors.primaryColor.inverted, BlendMode.srcIn),
              ),
              SizedBox(
                  height: screenHeight * _UIFactors.smallVerticalSpacingFactor),
              Text(
                widget.title,
                style: TextStyle(
                  fontSize: screenWidth * _UIFactors.titleFontSizeFactor,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryColor.inverted,
                ),
              ),
              Divider(
                  thickness: 0.5,
                  color: AppColors.border.withValues(alpha: 0.5)),
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight:
                        screenHeight * _UIFactors.maxContentHeightFactor),
                child: RadioGroup<String>(
                  groupValue: _selectedCode,
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCode = value);
                      widget.onSelectionChanged(value);
                    }
                  },
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: widget.items.length,
                    itemBuilder: (_, index) {
                      final item = widget.items[index];
                      if (item['isHeader'] == true) {
                        return Padding(
                          padding: EdgeInsets.only(
                            left: screenWidth *
                                _UIFactors.horizontalPaddingFactor *
                                1.5,
                            top: screenHeight *
                                _UIFactors.itemVerticalSpacingFactor *
                                (index == 0 ? 0.5 : 1.5),
                            bottom: screenHeight *
                                _UIFactors.itemVerticalSpacingFactor *
                                0.5,
                          ),
                          child: Text(
                            item['name'] as String,
                            style: TextStyle(
                              color: AppColors.tertiaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: screenWidth *
                                  _UIFactors.itemFontSizeFactor *
                                  0.9,
                            ),
                          ),
                        );
                      }

                      final String itemCode = item['code'] as String;
                      return ListTile(
                        title: Text(
                          item['name'] as String,
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.fade,
                          style: TextStyle(
                            fontSize:
                                screenWidth * _UIFactors.itemFontSizeFactor,
                            color: AppColors.primaryColor.inverted,
                          ),
                        ),
                        leading: Radio<String>(
                          value: itemCode,
                          activeColor: AppColors.primaryColor.inverted,
                        ),
                        onTap: () {
                          if (_selectedCode != itemCode) {
                            setState(() => _selectedCode = itemCode);
                            widget.onSelectionChanged(itemCode);
                          }
                        },
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: screenWidth *
                                _UIFactors.horizontalPaddingFactor),
                      );
                    },
                  ),
                ),
              ),
              InkWell(
                onTap: () => Navigator.of(context).pop(true),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(
                      vertical: screenHeight *
                          _UIFactors.buttonVerticalPaddingFactor),
                  decoration: BoxDecoration(
                    border: Border(
                        top: BorderSide(
                            color: AppColors.border.withValues(alpha: 0.5),
                            width: 0.5)),
                  ),
                  child: Text(
                    l10n.changeModel,
                    style: TextStyle(
                      fontSize: screenWidth * _UIFactors.itemFontSizeFactor,
                      color: AppColors.senaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
