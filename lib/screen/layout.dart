part of '../screen.dart';

extension _MainScreenStateLayout on MainScreenState {
  int _getCurrentViewIndex() {
    switch (_currentView) {
      case MainScreenView.chat:
        return 0;
      case MainScreenView.library:
        return 1;
      case MainScreenView.news:
        return 2;
      case MainScreenView.create:
        return 3;
      case MainScreenView.arts:
        return 4;
      case MainScreenView.roleplay:
        return 5;
      case MainScreenView.documents:
        return 6;
      case MainScreenView.tasks:
        return 7;
      case MainScreenView.plugins:
        return 8;
      case MainScreenView.space:
        return 9;
    }
  }

  Widget _buildCurrentScreenWidget() {
    // Mount each tab on demand. Keep visited tabs alive across transitions.
    return FadeIndexedStack(
      key: _tabsKey,
      backPreview: _backPreview,
      cover:_axonController, transient:const {8,9},
      index: _getCurrentViewIndex(),
      children: [
        // Index 0: Chat
        RepaintBoundary(
          child: ErrorBoundary(child: ChatController(key: chatScreenKey)),
        ),
        // Index 1: Library
        RepaintBoundary(child: LibraryScreen(key: libraryScreenKey)),
        // Index 2: News
        const RepaintBoundary(child: NewsScreen()),
        // Index 3: Create AI
        // PERF: Selector guards rebuilds — only fires when model list length
        // changes, not on every ModelCatalogProvider notification.
        RepaintBoundary(
          child: Selector<ModelCatalogProvider, List<ModelEntity>>(
            selector: (_, catalog) => catalog.allModels,
            shouldRebuild: (prev, next) => prev.length != next.length,
            builder: (context, models, _) =>
                ModelCreationHost(availableBaseModels: models),
          ),
        ),
        // Index 4: Arts
        const RepaintBoundary(child: ArtsScreen()),
        // Index 5: Roleplay / Discover
        const RepaintBoundary(child: DiscoverScreen()),
        // Index 6: Documents
        const RepaintBoundary(child: DocumentLibraryScreen()),
        // Index 7: Tasks and local reminders
        const RepaintBoundary(child: TasksScreen()),
        if (_pluginUid != null)
          RepaintBoundary(
            child: PluginPage(
              key: ValueKey(_pluginUid),
              api: PluginClient(_pluginUid!),
            ),
          )
        else
          const SizedBox.shrink(),
        const RepaintBoundary(child: SpacePage()),
      ],
    );
  }

  Widget _buildMainContent(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    double standardAxonWidth,
    bool isRtl,
    double directionMultiplier,
    List<Color> gradientColors,
  ) {
    final pinned = SidebarPane.fits(Size(screenWidth, screenHeight));
    return Title(
      title: 'Cortex',
      color: AppColors.background,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, dynamic _) async {
          if (didPop) return;

          if (_isSearchFocused) {
            if (_searchModeController.value > 0.1) {
              _searchModeController.reverse();
            } else {
              FocusManager.instance.primaryFocus?.unfocus();
              _updateView(() => _isSearchFocused = false);
            }
            return;
          }

          if (_axonController.value > 0.0) {
            closeAxon();
            return;
          }

          if (_currentView != MainScreenView.chat) {
            _updateCurrentView(MainScreenView.chat);
            return;
          }

          if (context.read<InputProvider>().collapseDraft()) return;
          if (MediaQuery.viewInsetsOf(context).bottom > 0) {
            _forceCloseKeyboard();
            return;
          }

          final ChatControllerState? chatState = chatScreenKey.currentState;
          if (chatState != null) {
            if (!chatState.handleSystemBackPress()) return;
          }

          await SystemNavigator.pop();
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          resizeToAvoidBottomInset: false,
          body: Listener(
            onPointerDown: (_) {
              if (!_axonIsPresent) {
                context.read<IntrovertNotificationService>().dismissCurrentNotification();
              }
            },
            child: pinned
                ? Row(
                    children: [
                      SizedBox(
                        width: standardAxonWidth,
                        child: _getAxonWidget(
                          true,
                          _getCurrentViewIndex(),
                          standardAxonWidth,
                          pinned: true,
                        ),
                      ),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (ctx, constraints) => SidebarPane(
                            child: MediaQuery(
                              data: MediaQuery.of(ctx)
                                  .copyWith(size: constraints.biggest),
                              child: _buildCurrentScreenWidget(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : GestureDetector(
                    onHorizontalDragStart: (details) {
                      if (defaultTargetPlatform == TargetPlatform.iOS &&
                          _currentView == MainScreenView.chat &&
                          !_isSearchFocused && _axonController.value == 0 &&
                          details.globalPosition.dx < 32) {
                        _edgeDraft = context.read<InputProvider>().draftBack;
                        _edgeProgress = 0;
                        if (_edgeDraft != null) return;
                      }
                      if (defaultTargetPlatform == TargetPlatform.iOS &&
                          details.globalPosition.dx < 28 && _axonController.value == 0 &&
                          _currentView != MainScreenView.chat && !_isSearchFocused) {
                        _tabGesture = true;
                        _backPreview.stop();
                        return;
                      }
                      _onDragStart(details);
                    },
                    onHorizontalDragUpdate: (details) {
                      if (_edgeDraft != null) {
                        _edgeProgress = (_edgeProgress + details.delta.dx / screenWidth)
                            .clamp(0.0, 1.0);
                        _edgeDraft?.previewDraftBack(_edgeProgress);
                        return;
                      }
                      if (_tabGesture) {
                        _backPreview.value += details.delta.dx / screenWidth;
                      } else {
                        _onDragUpdate(details);
                      }
                    },
                    onHorizontalDragEnd: (details) {
                      if (_edgeDraft != null) {
                        _edgeDraft?.finishDraftBack(_edgeProgress > .42 ||
                            details.velocity.pixelsPerSecond.dx > 720);
                        _edgeDraft = null;
                        return;
                      }
                      if (_tabGesture) {
                        _finishTabBack(_backPreview.value > .42 || details.velocity.pixelsPerSecond.dx > 720);
                      } else {
                        _onDragEnd(details);
                      }
                    },
                    onHorizontalDragCancel: () {
                      if (_edgeDraft != null) {
                        _edgeDraft?.finishDraftBack(false);
                        _edgeDraft = null;
                        return;
                      }
                      if (_tabGesture) {
                        _finishTabBack(false);
                        return;
                      }
                      if (screenWidth < CortexDesign.expanded &&
                          !_ignoreDrag &&
                          _axonController.value > 0 &&
                          _axonController.value < 1) {
                        _animateAxonTo(_startedOpen ? 1.0 : 0.0);
                      }
                    },
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _axonController,
                        _elasticController,
                        _searchModeController,
                      ]),
                      child: _buildCurrentScreenWidget(),
                      builder: (context, child) {
                        final double rawValue = _axonController.value;
                        final mainContent = ExcludeFocus(
                          excluding: rawValue > 0,
                          child: child!,
                        );
                        if (screenWidth < CortexDesign.expanded) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              AxonBackdrop(
                                progress: rawValue,
                                child: ExcludeSemantics(
                                  excluding: rawValue > 0,
                                  child: IgnorePointer(
                                    ignoring: rawValue > 0,
                                    child: Column(
                                      children: [
                                        Expanded(child: mainContent),
                                        _buildBottomNavigationBar(context),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              AxonTransition(
                                progress: rawValue,
                                surface: AppColors.background,
                                child: _getAxonWidget(
                                  rawValue > 0,
                                  _getCurrentViewIndex(),
                                  screenWidth,
                                ),
                              ),
                            ],
                          );
                        }
                        final double searchValue = Curves.easeInOutCubic
                            .transform(_searchModeController.value);

                        final double visibleAxonWidth =
                            standardAxonWidth + _elasticWidth;
                        final double currentAxonWidth =
                            visibleAxonWidth +
                            ((screenWidth - visibleAxonWidth) * searchValue);

                        final double axonOpenOffset =
                            (standardAxonWidth * rawValue) + _elasticWidth;
                        final double searchOffset =
                            (screenWidth - axonOpenOffset) * searchValue;

                        final double mainScreenX =
                            (axonOpenOffset + searchOffset) *
                            directionMultiplier;

                        final double axonReveal = Curves.easeInOutCubic
                            .transform(rawValue.clamp(0.0, 1.0).toDouble());
                        final double axonBlur = 9.0 * (1.0 - axonReveal);
                        double axonParallaxX =
                            -(standardAxonWidth * 0.3) * (1.0 - axonReveal);
                        if (searchValue > 0) {
                          axonParallaxX = axonParallaxX * (1.0 - searchValue);
                        }
                        axonParallaxX *= directionMultiplier;

                        return Stack(
                          children: [
                            // --- LAYER 1: Axon (Sidebar) ---
                            IgnorePointer(
                              ignoring: axonReveal < 0.75,
                              child: Opacity(
                                opacity: axonReveal,
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: axonBlur,
                                    sigmaY: axonBlur,
                                  ),
                                  child: Transform.translate(
                                    offset: Offset(axonParallaxX, 0),
                                    child: SizedBox(
                                      width: currentAxonWidth,
                                      height: screenHeight,
                                      child: Stack(
                                        children: [
                                          Align(
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: _getAxonWidget(
                                              rawValue > 0.0,
                                              _getCurrentViewIndex(),
                                              standardAxonWidth,
                                            ),
                                          ),
                                          if (rawValue < 1.0)
                                            IgnorePointer(
                                              child: Container(
                                                color: Colors.black.withValues(
                                                  alpha:
                                                      0.25 * (1.0 - rawValue),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // --- LAYER 2: MAIN SCREEN (Front) ---
                            // No scaling, rounding, or darkening — only translate.
                            Transform.translate(
                              offset: Offset(mainScreenX, 0),
                              child: Container(
                                clipBehavior: Clip.hardEdge,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  boxShadow: [
                                    if (rawValue > 0)
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.2 * rawValue,
                                        ),
                                        blurRadius: 30,
                                        spreadRadius: -5,
                                        offset: Offset(
                                          -15 * directionMultiplier,
                                          0,
                                        ),
                                      ),
                                  ],
                                ),
                                // PERFORMANCE: Removed MediaQuery wrapper that caused
                                // ~60 rebuilds per keyboard animation. resizeToAvoidBottomInset
                                // is already false; scroll button reads keyboard height in its
                                // own isolated AnimatedBuilder (view.dart:370).
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        children: [
                                          mainContent,
                                          Align(
                                            alignment: isRtl
                                                ? Alignment.centerRight
                                                : Alignment.centerLeft,
                                            child: Container(
                                              width: 1.0,
                                              height:
                                                  (screenHeight * 0.6) *
                                                  rawValue,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: gradientColors,
                                                  stops: const [
                                                    0.0,
                                                    0.3,
                                                    0.7,
                                                    1.0,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (rawValue > 0 && searchValue == 0)
                                            GestureDetector(
                                              onTap: closeAxon,
                                              behavior:
                                                  HitTestBehavior.translucent,
                                              child: Container(
                                                color: Colors.transparent,
                                                width: double.infinity,
                                                height: double.infinity,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    _buildBottomNavigationBar(context),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
