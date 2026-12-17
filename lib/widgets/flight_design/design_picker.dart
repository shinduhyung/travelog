import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/utils/premium_lock.dart';

/// A grid of live previews. Returns the tapped index, or null when closed.
Future<int?> showDesignPicker(
  BuildContext context, {
  required List<String> labels,
  required int selected,
  required Size previewSize,
  required Widget Function(BuildContext context, int index) preview,
  bool Function(int index)? isLocked,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFFF4F5F8),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * .86,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Choose a design'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              // Subscribing from a locked tile unlocks the grid in place.
              listenable: SubscriptionService.instance,
              builder: (context, _) => GridView.builder(
              key: const ValueKey('design-grid'),
              padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
                childAspectRatio: .66,
              ),
              itemCount: labels.length,
              itemBuilder: (context, index) {
                final on = index == selected;
                final locked = isLocked?.call(index) ?? false;
                return GestureDetector(
                  key: ValueKey('design-option-$index'),
                  onTap: () => locked
                      ? PremiumLock.paywall(sheetContext, 'design_picker')
                      : Navigator.pop(sheetContext, index),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              foregroundDecoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: on
                                      ? const Color(0xFF7B4DFF)
                                      : const Color(0xFFD8DBE3),
                                  width: on ? 3 : 1,
                                ),
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: IgnorePointer(
                                child: ExcludeSemantics(
                                  child: FittedBox(
                                    fit: BoxFit.fitWidth,
                                    alignment: Alignment.topCenter,
                                    clipBehavior: Clip.hardEdge,
                                    child: SizedBox.fromSize(
                                      size: previewSize,
                                      child: TickerMode(
                                        enabled: false,
                                        child: preview(context, index),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (locked)
                              const Positioned(
                                right: 8,
                                top: 8,
                                child: LockBadge(),
                              ),
                            if (on)
                              const Positioned(
                                right: 8,
                                bottom: 8,
                                child: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: Color(0xFF7B4DFF),
                                  child: Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${index + 1}. ${tr(labels[index])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            ),
          ),
        ],
      ),
    ),
  );
}
