part of '../screen.dart';

extension _MainScreenStateGestures on MainScreenState {
  void _closeAxonWithAnimation() {
    // Close any open context menu (Long Press Panel)
    ActionPanelController.closeCurrent();

    AnalyticsService().logSidebarClosed();

    if (_isSearchFocused) {
      FocusManager.instance.primaryFocus?.unfocus();
      _updateView(() => _isSearchFocused = false);
      _searchModeController.reverse();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }

    if (_elasticWidth > 0) {
      _updateView(() => _elasticWidth = 0.0);
    }
    _animateAxonTo(0.0);
  }

  void _animateAxonTo(double target) {
    if (target > 0.0) {
      _beginAxonInteraction();
    }
    final mobile = MediaQuery.sizeOf(context).width < CortexDesign.expanded;
    final settle = target == 0
        ? _axonController.animateBack
        : _axonController.animateTo;
    settle(
      target,
      duration: axonSettleDuration(
        from: _axonController.value,
        target: target,
        reduced: MediaQuery.disableAnimationsOf(context),
      ),
      curve: mobile ? Curves.easeOut : Curves.easeOutCubic,
    );
  }

  void _onDragStart(DragStartDetails details) {
    _startedOpen = _axonController.value >= 0.5;
    _accumulatedDrag = 0.0;
    _hasTriggeredNavigation = false;

    final double screenW = MediaQuery.of(context).size.width;
    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;

    if (isRtl) {
      if (details.globalPosition.dx < 25.0) {
        _ignoreDrag = true;
        return;
      }
    } else {
      if ((screenW >= CortexDesign.expanded || !_startedOpen) &&
          details.globalPosition.dx > screenW - 25.0) {
        _ignoreDrag = true;
        return;
      }
    }

    _ignoreDrag = false;

    // Auto-close any open panel when user starts dragging the drawer
    ActionPanelController.closeCurrent();

    if (_axonController.value == 0) {
      _beginAxonInteraction();
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_ignoreDrag) return;

    if (!_isSearchFocused) {
      final focusNode = FocusManager.instance.primaryFocus;
      if (focusNode != null && focusNode.hasFocus) {
        focusNode.unfocus();
        SystemChannels.textInput.invokeMethod('TextInput.hide');
      }
    }

    final double screenW = MediaQuery.of(context).size.width;
    // Keep drag distance consistent with the responsive drawer geometry.
    final double standardAxonW = screenW < CortexDesign.expanded
        ? screenW
        : CortexDesign.drawerWidth(screenW);
    // searchGapW is 0 in full-width mode; guard against division by zero.
    final double searchGapW = (screenW * 0.15).clamp(1.0, double.infinity);
    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;

    final double rawDelta = details.primaryDelta!;
    final double delta = isRtl ? -rawDelta : rawDelta;

    if (_currentView == MainScreenView.library &&
        _axonController.value == 0 &&
        !_hasTriggeredNavigation) {
      if (delta < 0) {
        _accumulatedDrag += delta;
        if (_accumulatedDrag.abs() > 60) {
          _hasTriggeredNavigation = true;
          CortexHaptics.lightImpact();
          context.read<ModelCatalogProvider>().openCreateScreen(context);
          _accumulatedDrag = 0.0;
          return;
        }
      }
    }
    // -------------------------------------------------------------

    if (_isSearchFocused) {
      if (delta > 0) {
        if (_axonController.value < 1.0) {
          _axonController.value += delta / standardAxonW;
        } else {
          _searchModeController.value += delta / searchGapW;
        }
      } else {
        if (_searchModeController.value > 0.0) {
          _searchModeController.value += delta / searchGapW;
        } else {
          _axonController.value += delta / standardAxonW;
        }
      }
      return;
    }

    if (screenW < CortexDesign.expanded) {
      _axonController.value += delta / screenW;
      return;
    }
    if (_axonController.value >= 1.0 && delta > 0) {
      _updateView(() {
        double resistance =
            1.0 - (_elasticWidth / (screenW * 0.3)).clamp(0.0, 0.4);
        _elasticWidth += delta * 0.7 * resistance;
      });
    } else if (_elasticWidth > 0) {
      _updateView(() {
        _elasticWidth += delta;
        if (_elasticWidth < 0) {
          double remainingDelta = _elasticWidth;
          _elasticWidth = 0.0;
          _axonController.value += remainingDelta / standardAxonW;
        }
      });
    } else {
      _axonController.value += delta / standardAxonW;
    }
  }

  void _onDragEnd(DragEndDetails details) {
    if (_hasTriggeredNavigation) {
      _hasTriggeredNavigation = false;
      return;
    }

    if (_ignoreDrag) {
      _ignoreDrag = false;
      return;
    }

    final bool isRtl =
        MediaQuery.sizeOf(context).width >= CortexDesign.expanded &&
        Directionality.of(context) == TextDirection.rtl;
    final double rawVelocity = details.primaryVelocity ?? 0;
    final double velocity = isRtl ? -rawVelocity : rawVelocity;

    if (MediaQuery.sizeOf(context).width < CortexDesign.expanded) {
      final open = velocity.abs() > 300
          ? velocity > 0
          : _axonController.value > (_startedOpen ? 0.72 : 0.28);
      if (open != _startedOpen) CortexHaptics.selectionClick();
      if (open) {
        _animateAxonTo(1.0);
      } else if (_startedOpen) {
        _closeAxonWithAnimation();
      } else {
        _animateAxonTo(0.0);
      }
      return;
    }

    if (_isSearchFocused) {
      if (velocity < -1200) {
        closeAxon();
        return;
      }
      if (velocity < -500) {
        if (_searchModeController.value > 0.0) {
          _searchModeController.reverse();
        } else {
          closeAxon();
        }
        return;
      }
      if (velocity > 500) {
        _searchModeController.forward();
        _animateAxonTo(1.0);
        return;
      }

      if (_searchModeController.value > 0.5) {
        _searchModeController.forward();
        _animateAxonTo(1.0);
      } else if (_axonController.value > 0.5) {
        _searchModeController.reverse();
        _animateAxonTo(1.0);
      } else {
        closeAxon();
      }
      return;
    }

    if (_elasticWidth > 0) {
      _runElasticSpringBack();
      _axonController.value = 1.0;
      return;
    }

    if (velocity > 300) {
      _animateAxonTo(1.0);
    } else if (velocity < -300) {
      _animateAxonTo(0.0);
    } else {
      // Sensitivity threshold for position: if opened even ~20%, snap it open fully!
      if (_axonController.value > 0.2) {
        _animateAxonTo(1.0);
      } else {
        _animateAxonTo(0.0);
      }
    }
  }

  void _runElasticSpringBack() {
    _elasticController?.dispose();
    _elasticController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    final double startElastic = _elasticWidth;
    final Animation<double> curve = CurvedAnimation(
      parent: _elasticController!,
      curve: Curves.easeOutQuad,
    );

    _elasticController!.addListener(() {
      _updateView(() {
        _elasticWidth = startElastic * (1 - curve.value);
      });
    });

    _elasticController!.forward();
  }
}
