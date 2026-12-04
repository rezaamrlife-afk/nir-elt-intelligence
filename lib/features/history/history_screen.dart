import 'package:flutter/material.dart';

import '../../core/ext.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../data/modes.dart';
import '../shell/shell_scaffold.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _q = '';

  String _bucket(BuildContext c, DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return c.t('today');
    if (diff == 1) return c.t('yesterday');
    return c.t('earlier');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    final q = _q.trim().toLowerCase();
    final chats = app.chats
        .where((c) => q.isEmpty || c.title.toLowerCase().contains(q))
        .toList();

    final rows = <Object>[];
    String? last;
    for (final c in chats) {
      final b = _bucket(context, c.updated);
      if (b != last) {
        rows.add(b);
        last = b;
      }
      rows.add(c);
    }

    return ShellScaffold(
      title: context.t('nav_history'),
      body: Centered(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: context.t('searchChats'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: nir.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: nir.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: nir.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.cs.primary, width: 1.4),
                  ),
                ),
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: Text(context.t('noChats'),
                          style: TextStyle(color: nir.secondaryText)),
                    )
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (_, i) {
                        final r = rows[i];
                        if (r is String) return SectionLabel(r);
                        final c = r as Chat;
                        final mode = modeById(c.modeId);
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                          child: ListTile(
                          leading: ModeAvatar(mode: mode, size: 40),
                          title: Text(
                            c.title.isEmpty ? context.t('newChat') : c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${mode.name} · ${c.messages.length}'
                            '${c.isSample ? ' · ${context.t('sample')}' : ''}',
                            style: TextStyle(fontSize: 12.5, color: nir.secondaryText),
                          ),
                          trailing: IconButton(
                            tooltip: context.t('delete'),
                            icon: Icon(Icons.delete_outline_rounded, color: nir.secondaryText),
                            onPressed: () => app.deleteChat(c.id),
                          ),
                          onTap: () => app.openChat(c.id),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
