import 'package:flutter/material.dart';

import 'photo.dart';

typedef RowData = Map<String, dynamic>;
typedef SaveData = Future<void> Function(RowData values);
List<RowData> rows(dynamic value) => List<RowData>.from(value as List);
String str(RowData row, String key) => row[key]?.toString() ?? '';
List<String> names(List<RowData> values, [String key = 'name']) =>
    values
        .map((row) => str(row, key))
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String shortDate(String value) {
  final d = DateTime.tryParse(value);
  return d == null ? value : '${d.day}/${d.month}/${d.year}';
}

String amount(dynamic value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '');

abstract class LoadedPage<T extends StatefulWidget, D> extends State<T> {
  late Future<D> data;
  bool busy = false;
  Future<D> fetch();
  @override
  void initState() {
    super.initState();
    data = fetch();
  }

  void reload() {
    if (mounted) {
      setState(() {
        data = fetch();
      });
    }
  }

  Future<void> change(Future<dynamic> Function() request) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await request();
      reload();
    } catch (error) {
      if (mounted) message(context, error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget ready(Widget Function(D) child, {bool showRefresh = true}) =>
      FutureBuilder<D>(
        future: data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return EmptyPanel(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa tải được dữ liệu',
              detail: snapshot.error.toString(),
              action: TextButton(
                onPressed: reload,
                child: const Text('Thử lại'),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showRefresh)
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Cập nhật dữ liệu',
                    onPressed: reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ),
              child(snapshot.data as D),
            ],
          );
        },
      );
}

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

class FeatureBody extends StatelessWidget {
  const FeatureBody(
    this.title, {
    super.key,
    this.action,
    this.banner,
    this.showHeader = true,
    required this.children,
  });
  final String title;
  final Widget? action;
  final Widget? banner;
  final bool showHeader;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.symmetric(
      horizontal: MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
      vertical: 20,
    ),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (banner != null) ...[
                banner!,
                const SizedBox(height: 18),
              ] else if (showHeader) ...[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    ?action,
                  ],
                ),
                const SizedBox(height: 18),
              ],
              ...children,
            ],
          ),
        ),
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.count});
  final String text;
  final int? count;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        if (count != null)
          Text('$count', style: Theme.of(context).textTheme.labelLarge),
      ],
    ),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.action,
    this.imageAsset,
  });
  final IconData icon;
  final String title;
  final String? detail;
  final Widget? action;
  final String? imageAsset;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            if (imageAsset != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  imageAsset!,
                  height: 110,
                  width: 200,
                  fit: BoxFit.cover,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: cs.primary, size: 32),
              ),
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            if (detail != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                ),
              ),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox(this.hint, this.onChanged, {super.key});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded),
      hintText: hint,
      border: const OutlineInputBorder(),
    ),
  );
}

class RowMenu extends StatelessWidget {
  const RowMenu({
    super.key,
    required this.edit,
    required this.remove,
    this.receive,
    this.discard,
  });
  final VoidCallback edit, remove;
  final VoidCallback? receive, discard;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Tùy chọn',
    onSelected: (s) => s == 'edit'
        ? edit()
        : s == 'discard'
        ? discard?.call()
        : s == 'stock'
        ? receive?.call()
        : remove(),
    itemBuilder: (context) => [
      if (discard != null)
        const PopupMenuItem(
          value: 'discard',
          child: Text('Bỏ đi (hỏng, hết hạn)'),
        ),
      if (receive != null)
        const PopupMenuItem(value: 'stock', child: Text('Nhập vào tủ lạnh')),
      const PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
      const PopupMenuItem(value: 'remove', child: Text('Xóa')),
    ],
  );
}

Future<bool> confirmDelete(BuildContext context, String item) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa mục này?'),
        content: Text(item),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    ) ??
    false;

enum FieldType { text, number, day, select, multiple, paragraph, photo }

class EntryField {
  const EntryField(
    this.key,
    this.label, {
    this.type = FieldType.text,
    this.value = '',
    this.optional = false,
    this.options = const [],
    this.initialChoices = const [],
    this.limit,
    this.createOption,
    this.suggest,
  });
  final String key, label, value;
  final bool optional;
  final FieldType type;
  final List<String> options, initialChoices;
  final double? limit;
  final Future<String?> Function(Map<String, dynamic>)? suggest;
  final Future<String?> Function()? createOption;
}

Future<bool> editEntry(
  BuildContext context,
  String title,
  List<EntryField> fields,
  SaveData save, {
  String submit = 'Lưu',
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _EntryEditor(
          title: title,
          fields: fields,
          save: save,
          submit: submit,
        ),
      ) ??
      false;
}

class _EntryEditor extends StatefulWidget {
  const _EntryEditor({
    required this.title,
    required this.fields,
    required this.save,
    required this.submit,
  });
  final String title, submit;
  final List<EntryField> fields;
  final SaveData save;
  @override
  State<_EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<_EntryEditor> {
  final form = GlobalKey<FormState>();
  final values = <String, dynamic>{};
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      values[f.key] = f.type == FieldType.multiple
          ? List<String>.of(f.initialChoices)
          : f.value;
    }
  }

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.save(values);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString();
          saving = false;
        });
      }
    }
  }

  Widget field(EntryField f) {
    if (f.type == FieldType.photo) {
      final preview = photoThumbnail(values[f.key]);
      return Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ?preview,
          OutlinedButton.icon(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(f.label),
            onPressed: () async {
              try {
                final result = await pickPhoto();
                if (result != null && mounted) {
                  setState(() {
                    values[f.key] = result;
                    error = null;
                  });
                }
              } catch (e) {
                if (mounted) {
                  setState(
                    () =>
                        error = e is FormatException ? e.message : e.toString(),
                  );
                }
              }
            },
          ),
          if (preview != null)
            IconButton(
              tooltip: 'Gỡ ảnh',
              onPressed: () => setState(() => values[f.key] = ''),
              icon: const Icon(Icons.close),
            ),
        ],
      );
    }
    if (f.type == FieldType.day) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(f.label),
        subtitle: Text(
          values[f.key].toString().isEmpty
              ? 'Không có hạn'
              : shortDate(values[f.key]),
        ),
        leading: f.optional
            ? IconButton(
                tooltip: 'Không có hạn',
                icon: const Icon(Icons.event_busy),
                onPressed: () => setState(() => values[f.key] = ''),
              )
            : null,
        trailing: f.suggest == null
            ? const Icon(Icons.event_outlined)
            : IconButton(
                tooltip: 'Gợi ý hạn theo vị trí',
                icon: const Icon(Icons.auto_awesome_outlined),
                onPressed: saving
                    ? null
                    : () async {
                        final day = await f.suggest!(values);
                        if (day != null && mounted) {
                          setState(() => values[f.key] = day);
                        }
                      },
              ),
        onTap: () async {
          final current = DateTime.tryParse(values[f.key]) ?? DateTime.now();
          final chosen = await showDatePicker(
            context: context,
            initialDate: current,
            firstDate: DateTime(1900),
            lastDate: DateTime(2200),
          );
          if (chosen != null && mounted) {
            setState(() => values[f.key] = isoDay(chosen));
          }
        },
      );
    }
    if (f.type == FieldType.multiple) {
      final list = values[f.key] as List<String>;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(f.label),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final s in f.options)
                FilterChip(
                  label: Text(s),
                  selected: list.contains(s),
                  onSelected: (on) => setState(() {
                    if (on) {
                      list.add(s);
                    } else {
                      list.remove(s);
                    }
                  }),
                ),
            ],
          ),
        ],
      );
    }
    if (f.type == FieldType.select) {
      return DropdownButtonFormField<String>(
        key: ValueKey('${f.key}-${values[f.key]}'),
        isExpanded: true,
        decoration: InputDecoration(
          labelText: f.label,
          suffixIcon: f.createOption == null
              ? null
              : IconButton(
                  tooltip: 'Tạo thực phẩm mới',
                  icon: const Icon(Icons.add),
                  onPressed: saving
                      ? null
                      : () async {
                          final created = await f.createOption!();
                          if (created != null && mounted) {
                            setState(() {
                              if (!f.options.contains(created)) {
                                f.options.add(created);
                              }
                              values[f.key] = created;
                            });
                          }
                        },
                ),
        ),
        initialValue: f.options.contains(values[f.key])
            ? values[f.key] as String
            : null,
        validator: (v) => v == null && !f.optional
            ? 'Vui lòng chọn ${f.label.toLowerCase()}'
            : null,
        items: [
          for (final opt in f.options)
            DropdownMenuItem(
              value: opt,
              child: Text(opt, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => values[f.key] = v ?? '',
      );
    }
    return TextFormField(
      initialValue: f.value,
      maxLines: f.type == FieldType.paragraph ? 3 : 1,
      keyboardType: f.type == FieldType.number
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(labelText: f.label),
      onChanged: (s) => values[f.key] = s.trim(),
      validator: (s) {
        final text = (s ?? '').trim();
        if (text.isEmpty) {
          return f.optional ? null : 'Vui lòng nhập ${f.label.toLowerCase()}';
        }
        if (f.type == FieldType.number) {
          final number = double.tryParse(text.replaceAll(',', '.'));
          if (number == null || !number.isFinite || number <= 0) {
            return 'Nhập số lớn hơn 0';
          }
          if (f.limit != null && number > f.limit!) {
            return 'Số lượng còn lại là ${amount(f.limit)}';
          }
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Form(
          key: form,
          child: AbsorbPointer(
            absorbing: saving,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final f in widget.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: field(f),
                  ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: saving ? null : submit,
          child: Text(saving ? 'Đang lưu…' : widget.submit),
        ),
      ],
    ),
  );
}
