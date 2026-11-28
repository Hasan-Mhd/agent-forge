import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/curriculum/models.dart';
import '../../lesson/widgets/code_block.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'schema_builder.dart';

class McpBuilderScreen extends ConsumerStatefulWidget {
  const McpBuilderScreen({super.key});

  @override
  ConsumerState<McpBuilderScreen> createState() => _McpBuilderScreenState();
}

class _McpBuilderScreenState extends ConsumerState<McpBuilderScreen> {
  static const _key = 'mcp.spec';

  late ToolSpec _spec;

  /// Stable keys for parameter editors so their text fields keep state
  /// when parameters are added or removed.
  late List<int> _ids;
  int _nextId = 0;
  int _tab = 0; // 0 JSON · 1 Python

  late final _server = TextEditingController();
  late final _name = TextEditingController();
  late final _desc = TextEditingController();

  @override
  void initState() {
    super.initState();
    final raw = ref.read(labValuesProvider)[_key];
    _spec = raw == null ? const ToolSpec() : ToolSpec.fromJson(raw);
    _ids = [for (final _ in _spec.params) _nextId++];
    _server.text = _spec.serverName;
    _name.text = _spec.name;
    _desc.text = _spec.description;
  }

  @override
  void dispose() {
    _server.dispose();
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _update(ToolSpec next) {
    setState(() => _spec = next);
    ref.read(labValuesProvider.notifier).set(_key, next.toJson());
    final r = validateSpec(next);
    final custom = next.name != const ToolSpec().name && next.params.length >= 2;
    if (r.passes && custom) {
      final gained = ref.read(progressProvider.notifier).awardOnce(LabXp.mcpKey, LabXp.mcp);
      if (gained > 0) showXpSnack(context, 'Your first valid custom MCP tool', gained);
    }
  }

  void _reset() {
    const d = ToolSpec();
    _server.text = d.serverName;
    _name.text = d.name;
    _desc.text = d.description;
    setState(() => _ids = [for (final _ in d.params) _nextId++]);
    _update(d);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final result = validateSpec(_spec);
    final sample = _tab == 0
        ? CodeSample(
            title: 'tools/list entry (MCP JSON Schema)',
            language: 'json',
            filename: '${_spec.name.isEmpty ? 'tool' : _spec.name}.json',
            code: toolJsonString(_spec),
          )
        : CodeSample(
            title: 'FastMCP server (official Python SDK)',
            language: 'python',
            filename: 'server.py',
            code: fastMcpPython(_spec),
            note: 'Run with `uv run server.py`, then test it with `npx @modelcontextprotocol/inspector uv run server.py`.',
          );

    return LabScaffold(
      title: 'MCP Schema Builder',
      color: Lab.mcp.color,
      intro: 'Describe a tool the way a model will read it. The builder validates names, descriptions and '
          'parameters, then generates the MCP tool definition and a FastMCP server stub. '
          'Earn XP by building your own valid tool with at least two parameters.',
      actions: [IconButton(tooltip: 'Reset to example', icon: const Icon(Icons.restart_alt), onPressed: _reset)],
      children: [
        const LabSection('Tool'),
        TextField(
          controller: _server,
          decoration: const InputDecoration(labelText: 'Server name', hintText: 'orders'),
          onChanged: (v) => _update(_spec.copyWith(serverName: v.trim())),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Tool name (snake_case)', hintText: 'get_order_status'),
          onChanged: (v) => _update(_spec.copyWith(name: v.trim())),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _desc,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Description',
            hintText: 'What it does, when to use it (and not), what it returns',
          ),
          onChanged: (v) => _update(_spec.copyWith(description: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Read-only'),
          subtitle: const Text('readOnlyHint — hosts may skip confirmation'),
          value: _spec.readOnly,
          onChanged: (v) => _update(_spec.copyWith(readOnly: v, destructive: v ? false : _spec.destructive)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Destructive'),
          subtitle: const Text('destructiveHint — hosts should ask the user first'),
          value: _spec.destructive,
          onChanged: (v) => _update(_spec.copyWith(destructive: v, readOnly: v ? false : _spec.readOnly)),
        ),
        LabSection(
          'Parameters (${_spec.params.length})',
          trailing: TextButton.icon(
            onPressed: () {
              setState(() => _ids = [..._ids, _nextId++]);
              _update(_spec.copyWith(params: [..._spec.params, const ParamSpec()]));
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'),
          ),
        ),
        for (final (i, p) in _spec.params.indexed)
          _ParamEditor(
            key: ValueKey(_ids[i]),
            param: p,
            onChanged: (np) {
              final list = [..._spec.params]..[i] = np;
              _update(_spec.copyWith(params: list));
            },
            onRemove: () {
              setState(() => _ids = [..._ids]..removeAt(i));
              _update(_spec.copyWith(params: [..._spec.params]..removeAt(i)));
            },
          ),
        LabSection(
          'Validation',
          trailing: Text('${result.errors} errors · ${result.warnings} warnings', style: t.labelSmall),
        ),
        DiagnosticsList(result: result, emptyText: 'Valid tool definition.'),
        const LabSection('Generated code'),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('JSON Schema'), icon: Icon(Icons.data_object)),
            ButtonSegment(value: 1, label: Text('FastMCP'), icon: Icon(Icons.code)),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        const SizedBox(height: 12),
        CodeBlock(sample: sample),
      ],
    );
  }
}

class _ParamEditor extends StatefulWidget {
  const _ParamEditor({super.key, required this.param, required this.onChanged, required this.onRemove});

  final ParamSpec param;
  final ValueChanged<ParamSpec> onChanged;
  final VoidCallback onRemove;

  @override
  State<_ParamEditor> createState() => _ParamEditorState();
}

class _ParamEditorState extends State<_ParamEditor> {
  late final _name = TextEditingController(text: widget.param.name);
  late final _desc = TextEditingController(text: widget.param.description);
  late final _enum = TextEditingController(text: widget.param.enumValues.join(', '));

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _enum.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.param;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Name', hintText: 'order_id'),
                      onChanged: (v) => widget.onChanged(p.copyWith(name: v.trim())),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove parameter',
                    icon: const Icon(Icons.delete_outline, color: AppColors.rose),
                    onPressed: widget.onRemove,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  children: [
                    DropdownButtonFormField<ParamType>(
                      initialValue: p.type,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: [
                        for (final t in ParamType.values)
                          DropdownMenuItem(value: t, child: Text(t.label)),
                      ],
                      onChanged: (t) => widget.onChanged(p.copyWith(type: t)),
                    ),
                    if (p.type == ParamType.enumeration) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _enum,
                        decoration: const InputDecoration(
                          labelText: 'Allowed values (comma-separated)',
                          hintText: 'low, normal, high',
                        ),
                        onChanged: (v) => widget.onChanged(p.copyWith(
                          enumValues: v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
                        )),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _desc,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Format and an example',
                      ),
                      onChanged: (v) => widget.onChanged(p.copyWith(description: v)),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Required'),
                      value: p.required,
                      onChanged: (v) => widget.onChanged(p.copyWith(required: v)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
