import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'domain.dart';
import 'vault.dart';
import 'memory.dart';

typedef RecordMap = Map<String, dynamic>;

class Books extends StatefulWidget {
  final Vault vault;
  final String folder;
  final RecordMap? draft;
  final DateTime? expires;
  const Books(this.vault, this.folder, {super.key, this.draft, this.expires});
  @override
  State<Books> createState() => _BooksState();
}

class _BooksState extends State<Books> with WidgetsBindingObserver {
  String book = 'Personal', query = '';
  List<RecordMap> rows = [];
  bool locked = false;
  Timer? deadline;
  void lock() {
    if (!mounted || locked) return;
    locked = true;
    rows.clear();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    const limit = Duration(minutes: 5);
    final remaining = widget.expires?.difference(DateTime.now()) ?? limit;
    deadline = Timer(remaining < limit ? remaining : limit, lock);
    final draft = widget.draft;
    if (draft != null) {
      query = draft['query'] ?? '';
      if (draft.containsKey('diary')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !locked) memory(draft['diary'] as String);
        });
      } else if (!draft.containsKey('query')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !locked) {
            edit(draft);
          }
        });
      }
    }
    if (draft == null) {
      startSection();
    } else {
      reload();
    }
  }

  void memory([String? pending]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Memory(widget.vault, initialNote: pending),
      ),
    );
  }

  Future<void> startSection() async {
    try {
      final prefs = await widget.vault.read('Learning');
      if (!mounted || locked || prefs.isEmpty) return;
      final section = prefs.single['shortcut'];
      if (section == shortcuts[1]) memory();
      if (section == shortcuts[2]) setState(() => book = 'Invoices');
    } catch (_) {
      if (mounted) info('Preference unavailable');
    } finally {
      if (mounted && !locked) await reload();
    }
  }

  @override
  void dispose() {
    deadline?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed ||
        (widget.expires != null && !widget.expires!.isAfter(DateTime.now()))) {
      lock();
    }
  }

  void info(String s) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
    }
  }

  Future<void> reload() async {
    final key = book;
    try {
      final data = await widget.vault.read(key);
      if (mounted && !locked && key == book) setState(() => rows = data);
    } catch (_) {
      info('Cannot decrypt records. No data was reset.');
    }
  }

  Future<void> edit([RecordMap? old]) async {
    final invoice = book == 'Invoices';
    final fields = invoice
        ? [
            'Number',
            'Business',
            'Customer',
            'Item',
            'Quantity',
            'Rate',
            'GST % (optional)',
            'GSTIN (if taxed)',
          ]
        : ['Name', 'Amount', 'Description'];
    final values = {
      for (final field in fields) field: old?[field]?.toString() ?? '',
    };
    final kinds = [
      'Income',
      'Expense',
      'Given',
      'Received',
      if (book == 'Business') ...['Customer due', 'Supplier due'],
    ];
    String type = old?['type'] ?? kinds.first;
    String date =
        old?['date'] ??
        DateTime.now()
            .toIso8601String()
            .substring(0, 16)
            .replaceFirst('T', ' ');
    final form = GlobalKey<FormState>();
    final record = await showDialog<RecordMap>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(invoice ? 'Invoice' : book),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!invoice)
                    DropdownButton<String>(
                      value: type,
                      isExpanded: true,
                      items: [
                        for (final k in kinds)
                          DropdownMenuItem(value: k, child: Text(k)),
                      ],
                      onChanged: (v) => update(() => type = v!),
                    ),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: c,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100),
                      );
                      if (d == null || !c.mounted) return;
                      final time = await showTimePicker(
                        context: c,
                        initialTime: TimeOfDay.now(),
                      );
                      if (time != null && c.mounted) {
                        update(
                          () => date =
                              DateTime(
                                    d.year,
                                    d.month,
                                    d.day,
                                    time.hour,
                                    time.minute,
                                  )
                                  .toIso8601String()
                                  .substring(0, 16)
                                  .replaceFirst('T', ' '),
                        );
                      }
                    },
                    child: Text(date),
                  ),
                  for (final f in fields)
                    TextFormField(
                      initialValue: values[f],
                      maxLength: 100,
                      decoration: InputDecoration(labelText: f),
                      onChanged: (v) => values[f] = v.trim(),
                      validator: (_) {
                        final v = values[f]!;
                        if (f == 'Description') return null;
                        if (f == 'GSTIN (if taxed)') {
                          if (v.isEmpty &&
                              values['GST % (optional)']!.isEmpty) {
                            return null;
                          }
                          return validGstin(v)
                              ? null
                              : 'Check GSTIN and checksum';
                        }
                        if (f == 'GST % (optional)' && v.isEmpty) return null;
                        if (v.isEmpty) return 'Required';
                        if (invoice && !validInvoiceText(v)) {
                          return 'Unsupported character or invisible control';
                        }
                        if (f == 'Number' &&
                            rows.any(
                              (r) => r['Number'] == v && r['id'] != old?['id'],
                            )) {
                          return 'Already used';
                        }
                        try {
                          if (f == 'Quantity' &&
                              (int.parse(v) < 1 || int.parse(v) > 10000)) {
                            return 'Enter 1–10000';
                          }
                          if ((f == 'Amount' || f == 'Rate') && paise(v) == 0) {
                            return 'Enter a positive amount';
                          }
                          if (f.startsWith('GST %') && paise(v) > 10000) {
                            return 'Maximum 100%';
                          }
                        } catch (_) {
                          return 'Check number';
                        }
                        return null;
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                Navigator.pop(c, <String, dynamic>{
                  ...values,
                  'date': date,
                  'type': invoice ? 'Invoice' : type,
                  if (old?['id'] != null) 'id': old!['id'],
                });
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (record == null || locked) return;
    try {
      await widget.vault.save(book, record);
      await reload();
    } catch (_) {
      info('Save failed');
    }
  }

  Future<void> remove(RecordMap row) async {
    final key = book;
    if (await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Delete this record?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ) !=
            true ||
        locked) {
      return;
    }
    try {
      await widget.vault.remove(key, row['id']);
      await reload();
      if (!mounted || locked) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Record removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              if (!mounted || locked) return;
              try {
                final copy = RecordMap.of(row)..remove('id');
                if (key == 'Invoices' &&
                    (await widget.vault.read(
                      key,
                    )).any((r) => r['Number'] == copy['Number'])) {
                  info('Number in use');
                  return;
                }
                await widget.vault.save(key, copy);
                await reload();
              } catch (_) {
                info('Restore failed');
              }
            },
          ),
        ),
      );
    } catch (_) {
      info('Delete failed');
    }
  }

  Future<void> preview(RecordMap row) async {
    late final Uint8List bytes;
    try {
      bytes = await invoicePdf(row);
    } catch (_) {
      if (mounted && !locked) {
        info('PDF unavailable. Check text and installed language fonts.');
      }
      return;
    }
    if (!mounted || locked) return;
    final folder = widget.folder;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          appBar: AppBar(
            title: Text('Invoice ${row["Number"]}'),
            actions: [
              IconButton(
                tooltip: 'Select parent folder',
                icon: const Icon(Icons.save_alt),
                onPressed: () async {
                  try {
                    await const MethodChannel(
                      'chutki/actions',
                    ).invokeMethod('save', {'text': folder, 'bytes': bytes});
                  } catch (_) {
                    if (c.mounted) info('Cannot save PDF');
                  }
                },
              ),
            ],
          ),
          body: PdfPreview(
            build: (_) => bytes,
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered =
        rows
            .where((r) => r.values.join(' ').toLowerCase().contains(query))
            .toList()
          ..sort((a, b) => b['date'].compareTo(a['date']));
    final net = filtered.fold<int>(
      0,
      (v, r) =>
          v +
          switch (r['type']) {
            'Income' || 'Received' => paise(r['Amount']),
            'Expense' || 'Given' => -paise(r['Amount']),
            _ => 0,
          },
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Private records'),
        actions: [
          IconButton(
            tooltip: 'Diary and learning memory',
            onPressed: memory,
            icon: const Icon(Icons.menu_book),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => edit(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          SegmentedButton<String>(
            segments: [
              for (final k in ['Personal', 'Business', 'Invoices'])
                ButtonSegment(value: k, label: Text(k)),
            ],
            selected: {book},
            onSelectionChanged: (v) {
              setState(() {
                book = v.first;
                rows = [];
                query = '';
              });
              reload();
            },
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextFormField(
              key: ValueKey(book),
              initialValue: query,
              decoration: const InputDecoration(
                hintText: 'Search name or YYYY-MM-DD',
              ),
              onChanged: (s) => setState(() => query = s.toLowerCase()),
            ),
          ),
          if (book != 'Invoices') Text('Cash change  •  INR ${money(net)}'),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: filtered.length,
              itemBuilder: (c, i) {
                final row = filtered[i];
                return ListTile(
                  title: Text(
                    book == 'Invoices'
                        ? '#${row["Number"]} · ${row["Customer"]}'
                        : '${row["type"]} · ${row["Name"]} · INR ${row["Amount"]}',
                  ),
                  subtitle: Text('${row["date"]} ${row["Description"] ?? ""}'),
                  onTap: () => edit(row),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (book == 'Invoices')
                        IconButton(
                          onPressed: () => preview(row),
                          icon: const Icon(Icons.picture_as_pdf),
                        ),
                      IconButton(
                        onPressed: () => remove(row),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

bool validInvoiceText(String text) =>
    text.isNotEmpty &&
    text.length <= 100 &&
    !RegExp(
      r'[^ -~\u0900-\u09ff\u0b00-\u0c7f₹]|[\p{Cc}\p{Cf}]',
      unicode: true,
    ).hasMatch(text);

Future<Uint8List> invoicePdf(RecordMap r) async {
  final fields = [
    for (final key in ['Number', 'Business', 'Customer', 'Item', 'date'])
      r[key] as String,
  ];
  if (!fields.every(validInvoiceText)) throw const FormatException();
  final gst = r['GST % (optional)'] as String;
  final bill = Bill(
    int.parse(r['Quantity']),
    paise(r['Rate']),
    gst.isEmpty ? 0 : paise(gst),
  );
  if (fields.any((value) => value.contains(RegExp(r'[^ -~]')))) {
    final lines = <String>[
      'INVOICE   #${r["Number"]}',
      r['date'],
      'From: ${r["Business"]}',
      if (gst.isNotEmpty) 'GSTIN: ${r["GSTIN (if taxed)"]}',
      'Bill to: ${r["Customer"]}',
      'Item: ${r["Item"]}',
      'Quantity: ${r["Quantity"]}    Rate: INR ${r["Rate"]}',
      'Subtotal: INR ${money(bill.subtotal)}',
      if (gst.isNotEmpty) 'GST ($gst%): INR ${money(bill.tax)}',
      'Grand total: INR ${money(bill.total)}',
    ];
    final result = await const MethodChannel(
      'chutki/actions',
    ).invokeMethod<Uint8List>('invoicePdf', {'lines': lines});
    if (result == null ||
        result.length < 5 ||
        String.fromCharCodes(result.take(5)) != '%PDF-') {
      throw const FormatException();
    }
    return result;
  }
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      build: (_) => [
        pw.Header(level: 0, text: 'INVOICE   #${r["Number"]}'),
        pw.Text(r['date']),
        pw.SizedBox(height: 24),
        pw.Text('From: ${r["Business"]}'),
        if (gst.isNotEmpty) pw.Text('GSTIN: ${r["GSTIN (if taxed)"]}'),
        pw.Text('Bill to: ${r["Customer"]}'),
        pw.SizedBox(height: 36),
        pw.TableHelper.fromTextArray(
          headers: ['Description', 'Qty', 'Rate (INR)', 'Subtotal'],
          data: [
            [r['Item'], r['Quantity'], r['Rate'], money(bill.subtotal)],
          ],
        ),
        pw.SizedBox(height: 18),
        if (gst.isNotEmpty) pw.Text('GST ($gst%): INR ${money(bill.tax)}'),
        pw.Divider(),
        pw.Text(
          'Grand total: INR ${money(bill.total)}',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
  return doc.save();
}
