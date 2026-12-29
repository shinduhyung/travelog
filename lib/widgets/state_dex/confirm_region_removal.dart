import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/models/admin_region.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:provider/provider.dart';

/// 지역 방문을 지우기 전에 묻는다. 도시·나라의 경고와 같은 문구다.
/// 방문을 끄면 날짜·사진·메모 기록도 함께 지워진다(SubregionProvider).
/// [onlyWithRecords]면 날짜·사진 등 적어 둔 내용이 있을 때만 묻는다.
Future<bool> confirmRegionRemoval(
  BuildContext context,
  AdminRegion region,
  String label, {
  bool onlyWithRecords = false,
}) async {
  final records = context.read<SubregionProvider>().regionRecords(region);
  final count = records.length;
  if (onlyWithRecords && records.every((r) => r.isBlank)) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Confirm Removal')),
      content: Text(count == 0
          ? tr('Are you sure you want to remove all visit records for $label?', entities: [label])
          : tr('Are you sure you want to remove all $count visit records for $label?', entities: [label])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tr('Yes, Remove'), style: const TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
  return ok == true;
}
