part of '../account.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    required this.email,
    required this.photo,
    required this.created,
    required this.loading,
    required this.onGallery,
    required this.onCamera,
    required this.onRemove,
    required this.onName,
    required this.onEmail,
  });
  final String name, email;
  final String? photo;
  final DateTime? created;
  final bool loading;
  final VoidCallback onGallery, onCamera, onName, onEmail;
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final side = MediaQuery.sizeOf(context).width < 360 ? 108.0 : 120.0;
    Widget action(String label, IconData icon, VoidCallback? tap) => Expanded(
      child: IconButton(
        tooltip: label,
        onPressed: tap,
        padding: EdgeInsets.zero,
        icon: VertexIcon(icon, size: 19),
      ),
    );
    Widget field(String label, String text, VoidCallback tap) => Expanded(
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: CortexGlass.ink.withValues(alpha: .6),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: profileFade(context),
                child: loading
                    ? const SizedBox(
                        height: 18,
                        width: 128,
                        child: ProfileShimmer(),
                      )
                    : Text(
                        text,
                        key: ValueKey(text),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: CortexGlass.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      children: [
        SizedBox(
          height: side,
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: profileFade(context),
                child: loading
                    ? SizedBox.square(
                        dimension: side,
                        child: const ClipOval(child: ProfileShimmer()),
                      )
                    : ProfilePhoto(url: photo, size: side),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 42,
                child: Column(
                  children: [
                    action(
                      l.actionGallery,
                      Icons.photo_library_outlined,
                      onGallery,
                    ),
                    action(l.actionCamera, Icons.camera_alt_outlined, onCamera),
                    action(l.remove, Icons.delete_outline, onRemove),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  children: [
                    field(l.displayName, name, onName),
                    field(l.email, email, onEmail),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (created != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                VertexIcon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: CortexGlass.ink.withValues(alpha: .62),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${l.createdOn}: ${DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(created!)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: CortexGlass.ink.withValues(alpha: .65),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
