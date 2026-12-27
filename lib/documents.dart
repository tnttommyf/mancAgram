import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'appearance.dart';

String byteLabel(int n) {
  if (n < 1024) return '$n B';
  var value = n.toDouble();
  for (final unit in ['KB', 'MB', 'GB', 'TB']) {
    value /= 1024;
    if (value < 1024) return '${value.toStringAsFixed(1)} $unit';
  }
  return '$n B';
}

class DocumentCard extends StatefulWidget {
  final Session session;
  final Json message;
  const DocumentCard(this.session, this.message, {super.key});
  @override
  State<DocumentCard> createState() => _DocumentCard();
}

class _DocumentCard extends State<DocumentCard> {
  static const channel = MethodChannel('com.mancagram.app/document');
  Json get doc => widget.message['content']['document'];
  Json get file => doc['document'];
  String get name => (doc['file_name'] as String? ?? '')
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(RegExp(r'[\x00-\x1f\u202a-\u202e\u2066-\u2069]'), '');
  bool busy = false;
  int received = 0;
  StreamSubscription<Json>? progress;
  @override
  void dispose() {
    progress?.cancel();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final s = widget.session, m = widget.message;
    setState(() {
      busy = true;
      received = 0;
    });
    try {
      Future<bool> allowed() async =>
          (await s.exportRights({
            'chat_id': m['chat_id'],
            'message_id': m['id'],
          }))['can_be_saved'] ==
          true;
      if (!await allowed()) throw StateError('protected');
      if (!mounted) return;
      progress = s.updates.listen((event) {
        if (mounted &&
            event['@type'] == 'updateFile' &&
            event['file']?['id'] == file['id']) {
          setState(
            () => received = event['file']['local']['downloaded_size'] ?? 0,
          );
        }
      });
      final path = await s.download(file);
      if (!mounted) return;
      if (!await File(path).exists()) throw StateError('missing');
      if (!await allowed()) throw StateError('protected');
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      await channel.invokeMethod('export', {
        'path': path,
        'name': name.isEmpty || name == '.' || name == '..' ? 'document' : name,
      });
    } catch (e) {
      if (mounted) {
        final protected = e is StateError && e.message == 'protected';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              protected
                  ? tr(
                      context,
                      'Telegram erlaubt das Speichern nicht',
                      'Telegram does not allow saving',
                    )
                  : tr(
                      context,
                      'Datei konnte nicht gespeichert werden',
                      'Unable to save file',
                    ),
            ),
          ),
        );
      }
    } finally {
      await progress?.cancel();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : '';
    final int size = file['size'] ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          switch (ext) {
            'ZIP' || 'RAR' || '7Z' => Icons.folder_zip_outlined,
            'PDF' => Icons.picture_as_pdf_outlined,
            'EPUB' => Icons.menu_book,
            'IPA' || 'APK' => Icons.apps,
            _ => Icons.insert_drive_file_outlined,
          },
          size: 24,
          color: Theme.of(c).colorScheme.primary,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? tr(c, 'Datei', 'File') : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                [
                  if (ext.isNotEmpty) ext,
                  if (busy) byteLabel(received),
                  if (size > 0) byteLabel(size),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
        if (busy)
          Padding(
            padding: const EdgeInsets.all(9),
            child: SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: size > 0 && received > 0
                    ? (received / size).clamp(0, 1)
                    : null,
              ),
            ),
          )
        else if (!widget.session.contentProtected(widget.message['chat_id']))
          IconButton(
            tooltip: tr(c, 'Speichern und öffnen', 'Save and open'),
            visualDensity: VisualDensity.compact,
            onPressed: save,
            icon: const Icon(Icons.download_rounded, size: 21),
          ),
      ],
    );
  }
}
