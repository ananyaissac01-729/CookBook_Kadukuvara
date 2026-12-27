import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

const foldersKey = 'folders_v1';
const _accent = Color(0xFFC0503A);

/// Saved folders plus any category already used by a recipe, sorted.
Future<List<String>> syncFolders(Iterable<String> used) async {
  final prefs = await SharedPreferences.getInstance();
  final all = {...?prefs.getStringList(foldersKey), ...used}
    ..removeWhere((f) => f.isEmpty);
  final sorted = all.toList()..sort();
  await prefs.setStringList(foldersKey, sorted);
  return sorted;
}

Future<void> saveFolders(List<String> folders) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(foldersKey, folders);
}

/// iOS-style name prompt. Returns null on cancel, blank or reserved names.
Future<String?> askFolderName(BuildContext context, {String initial = ''}) async {
  var name = initial;
  final result = await showCupertinoDialog<String>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(initial.isEmpty ? 'New folder' : 'Rename folder'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextFormFieldRow(
          initialValue: initial,
          autofocus: true,
          maxLength: 30,
          placeholder: 'Folder name',
          textCapitalization: TextCapitalization.words,
          padding: EdgeInsets.zero,
          decoration: BoxDecoration(
              color: CupertinoColors.white,
              borderRadius: BorderRadius.circular(8)),
          onChanged: (v) => name = v,
          onFieldSubmitted: (v) => Navigator.pop(ctx, v),
        ),
      ),
      actions: [
        CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, name),
            child: const Text('Save')),
      ],
    ),
  );
  final clean = result?.trim() ?? '';
  return clean.isEmpty || clean.toLowerCase() == 'all' ? null : clean;
}

/// iOS action sheet. Returns the tapped option, or null on cancel.
Future<String?> pickAction(
  BuildContext context,
  String title,
  List<String> options, {
  String? destructive,
}) {
  return showCupertinoModalPopup<String>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(title),
      actions: [
        for (final o in options)
          CupertinoActionSheetAction(
            isDestructiveAction: o == destructive,
            onPressed: () => Navigator.pop(ctx, o),
            child: Text(o,
                style: o == destructive ? null : const TextStyle(color: _accent)),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Cancel', style: TextStyle(color: _accent)),
      ),
    ),
  );
}
