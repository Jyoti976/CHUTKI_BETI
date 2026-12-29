import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'vault.dart';

class Memory extends StatefulWidget {
  final Vault vault;
  final String? initialNote;
  const Memory(this.vault, {super.key, this.initialNote});
  @override
  State<Memory> createState() => _MemoryState();
}

class _MemoryState extends State<Memory> {
  List<Map<String, dynamic>> notes = [];
  String filter = '';
  String? favorite;
  bool ready = false;
  @override
  void initState() {
    super.initState();
    load().then((_) {
      if (mounted &&
          ready &&
          widget.initialNote != null &&
          ModalRoute.of(context)?.isCurrent == true) {
        write(null, widget.initialNote!);
      }
    });
  }

  Future<void> load() async {
    try {
      final diary = await widget.vault.read('Diary');
      final preferences = await widget.vault.read('Learning');
      if (!mounted) return;
      setState(() {
        notes = diary;
        favorite = preferences.isEmpty ? null : preferences.single['shortcut'];
        ready = true;
      });
    } catch (_) {
      error();
    }
  }

  void error() {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Local memory unavailable')));
    }
  }

  Future<void> change(Future<void> Function() operation) async {
    if (!ready || !mounted) return;
    setState(() => ready = false);
    try {
      await operation();
    } catch (_) {
      error();
    }
    if (mounted) await load();
  }

  Future<void> write([Map<String, dynamic>? note, String pending = '']) async {
    var text = note?['text'] as String? ?? pending;
    final save = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('याद रखना • Local diary'),
        content: TextFormField(
          initialValue: text,
          maxLines: 5,
          maxLength: 2000,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Save locally'),
          ),
        ],
      ),
    );
    if (save == true && text.trim().isNotEmpty) {
      await change(
        () => widget.vault.save('Diary', {...?note, 'text': text.trim()}),
      );
    }
  }

  Future<void> export() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Export encrypted diary?'),
        content: const Text(
          'Choose a local folder. This copy needs the original app key and same profile. Uninstalling or clearing storage can make it unreadable. It cannot replace a nonempty diary.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Choose folder'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || !ready) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => ready = false);
    try {
      final bytes = await widget.vault.exportDiary();
      if (!mounted) return;
      final saved = await const MethodChannel(
        'chutki/actions',
      ).invokeMethod<bool>('exportDiary', {'bytes': bytes});
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              saved == true ? 'Encrypted diary saved' : 'Export cancelled',
            ),
          ),
        );
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Diary export failed')),
        );
      }
    } finally {
      if (mounted) setState(() => ready = true);
    }
  }

  Future<void> forget(int id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Permanently delete this entry?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) await change(() => widget.vault.remove('Diary', id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Local memory'),
      actions: [
        IconButton(
          tooltip: 'Export encrypted diary',
          onPressed: ready && notes.isNotEmpty ? export : null,
          icon: const Icon(Icons.save_alt),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Learning memory • Preferred section when opening records'),
        if (!ready) const LinearProgressIndicator(),
        DropdownButton<String>(
          value: favorite,
          hint: const Text('Default'),
          items: [
            for (final s in shortcuts)
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: ready ? (v) => change(() => widget.vault.prefer(v)) : null,
        ),
        TextButton(
          onPressed: ready
              ? () => change(() => widget.vault.prefer(null))
              : null,
          child: const Text('Reset learning memory'),
        ),
        const Divider(),
        FilledButton(
          onPressed: ready ? () => write() : null,
          child: const Text('New diary entry'),
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Search diary'),
          onChanged: (v) => setState(() => filter = v.toLowerCase()),
        ),
        for (final row in notes.where(
          (r) => r['text'].toString().toLowerCase().contains(filter),
        ))
          ListTile(
            title: Text(row['text']),
            onTap: ready ? () => write(row) : null,
            trailing: IconButton(
              tooltip: 'Delete entry',
              onPressed: ready ? () => forget(row['id']) : null,
              icon: const Icon(Icons.delete_outline),
            ),
          ),
      ],
    ),
  );
}
