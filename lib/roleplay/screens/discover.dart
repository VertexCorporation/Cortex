import 'package:cortex/overflow.dart';
import 'package:cortex/search_results.dart';
import 'package:cortex/search_bar.dart';
import 'package:cortex/l10n/app_localizations.dart';
import 'package:cortex/brand/icon.dart';
import 'package:cortex/sheet.dart';
import 'package:cortex/settings/preferences.dart';
import 'package:cortex/design.dart';
// lib/roleplay/screens/discover_screen.dart
//
// Character AI "Keşfet" (Discover) screen — full-featured discover + my bots.

import 'package:cortex/roleplay/screens/character.dart';
import 'package:cortex/roleplay/screens/roleplay.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme.dart';
import '../../app.dart';
import '../models/character.dart';
import '../provider.dart';

part 'discover/cards.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  final List<CharacterCategory> _categories = CharacterCategory.values;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _categories.length,
      vsync: this,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        context
            .read<RoleplayProvider>()
            .setCategory(_categories[_tabController.index]);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RoleplayProvider>().initialize();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    context.watch<ThemeProvider>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: -screenWidth * 0.2,
            child: Container(
              width: screenWidth * 0.82,
              height: screenHeight * 0.83,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    AppColors.senaryColor.withValues(alpha: 0.4),
                    AppColors.background.withValues(alpha: 0.0),
                  ],
                  stops: const [0.0, 0.7],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                _buildSearchBar(),
                _buildCategoryTabs(),
                Expanded(
                    child: SearchResults(
                        context.select<RoleplayProvider, String>(
                            (p) => p.searchQuery),
                        child: _buildCharacterGrid())),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _buildCreateFab(),
    );
  }

  Widget _buildHeader() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: CortexDesign.gutter(screenWidth)),
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keşfet',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.primaryColor.inverted,
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Karakterlerle sohbet et, maceraya dal',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: AppColors.tertiaryColor,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const Spacer(),
            _buildMyBotsButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildMyBotsButton() {
    return Consumer<RoleplayProvider>(
      builder: (context, rp, _) {
        final count = rp.userCharacters.length;
        return Material(
          color: AppColors.secondaryColor,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.hardEdge,
          child: InkWell(
            onTap: _openMyBots,
            splashColor: AppColors.primaryColor.inverted.withValues(alpha: 0.1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VertexIcon(Icons.smart_toy_rounded,
                      size: CortexDesign.icon,
                      color: AppColors.primaryColor.inverted),
                  const SizedBox(width: 6),
                  Text(
                    'Botlarım',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: AppColors.primaryColor.inverted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.senaryColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: EdgeInsets.only(
        left: CortexDesign.gutter(screenWidth),
        right: CortexDesign.gutter(screenWidth),
        top: 14,
      ),
      child: CortexSearchBar(
        controller: _searchController,
        hintText: AppLocalizations.of(context)!.searchHint,
        onChanged: (query) =>
            context.read<RoleplayProvider>().setSearchQuery(query),
      ),
    );
  }

  Widget _buildCategoryTabs() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          padding: EdgeInsets.symmetric(
              horizontal: CortexDesign.gutter(screenWidth)),
          scrollDirection: Axis.horizontal,
          itemCount: _categories.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final cat = _categories[index];
            final isSelected = index == _tabController.index;
            return GestureDetector(
              onTap: () {
                _tabController.animateTo(index);
                context.read<RoleplayProvider>().setCategory(cat);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected
                      ? cat.accentColor.withValues(alpha: 0.2)
                      : AppColors.secondaryColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? cat.accentColor : AppColors.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  cat.label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color:
                        isSelected ? cat.accentColor : AppColors.tertiaryColor,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCharacterGrid() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Consumer<RoleplayProvider>(
      builder: (context, rp, _) {
        if (rp.isLoading) {
          return _buildLoadingGrid();
        }

        final chars = rp.filteredCharacters;

        if (chars.isEmpty) {
          return _buildEmptyState();
        }

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(
            CortexDesign.gutter(screenWidth),
            16,
            CortexDesign.gutter(screenWidth),
            100,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: CortexDesign.columns(screenWidth),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.75,
          ),
          itemCount: chars.length,
          itemBuilder: (context, index) {
            return _CharacterCard(
              character: chars[index],
              onTap: () => _openCharacter(chars[index]),
            );
          },
        );
      },
    );
  }

  Widget _buildLoadingGrid() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        CortexDesign.gutter(screenWidth),
        16,
        CortexDesign.gutter(screenWidth),
        100,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: CortexDesign.columns(screenWidth),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.75,
      ),
      itemCount: 6,
      itemBuilder: (_, _) => _ShimmerCard(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VertexIcon(Icons.search_rounded,
              size: CortexDesign.icon,
              color: AppColors.tertiaryColor.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text(
            'Karakter bulunamadı',
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.primaryColor.inverted,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Kendi karakterini oluşturmayı dene!',
            style: TextStyle(
              fontFamily: 'Inter',
              color: AppColors.tertiaryColor,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 20),
          Material(
            color: AppColors.senaryColor,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.hardEdge,
            child: InkWell(
              onTap: _openCreateCharacter,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: const Text(
                  '+ Karakter Oluştur',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateFab() {
    return FloatingActionButton.extended(
      onPressed: _openCreateCharacter,
      backgroundColor: AppColors.senaryColor,
      foregroundColor: Colors.white,
      elevation: 4,
      icon: const VertexIcon(size: CortexDesign.icon, Icons.add_rounded),
      label: const Text(
        'Bot Oluştur',
        style: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _openCharacter(RoleplayCharacter character) {
    CortexHaptics.lightImpact();
    Navigator.of(context).push(
      cortexPanelRoute(
        builder: (_) => RoleplayChatScreen(character: character),
      ),
    );
  }

  void _openCreateCharacter() {
    CortexHaptics.lightImpact();
    Navigator.of(context).push(
      cortexPanelRoute(
        builder: (_) => const CreateCharacterScreen(),
      ),
    );
  }

  void _openMyBots() {
    CortexHaptics.lightImpact();
    showCortexSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _MyBotsSheet(),
    );
  }
}
