import 'dart:convert';

import '../debugger/lint.dart';

/// Model + code generators behind the MCP Tool Schema Builder lab.
enum ParamType {
  string('string', 'str'),
  integer('integer', 'int'),
  number('number', 'float'),
  boolean('boolean', 'bool'),
  stringList('array of strings', 'list[str]'),
  enumeration('enum (choice)', 'Literal');

  const ParamType(this.label, this.python);
  final String label;
  final String python;
}

class ParamSpec {
  const ParamSpec({
    this.name = '',
    this.type = ParamType.string,
    this.description = '',
    this.required = true,
    this.enumValues = const [],
  });

  final String name;
  final ParamType type;
  final String description;
  final bool required;
  final List<String> enumValues;

  ParamSpec copyWith({
    String? name,
    ParamType? type,
    String? description,
    bool? required,
    List<String>? enumValues,
  }) =>
      ParamSpec(
        name: name ?? this.name,
        type: type ?? this.type,
        description: description ?? this.description,
        required: required ?? this.required,
        enumValues: enumValues ?? this.enumValues,
      );

  Map<String, Object?> toJson() =>
      {'n': name, 't': type.name, 'd': description, 'r': required, 'e': enumValues};

  factory ParamSpec.fromJson(Map j) => ParamSpec(
        name: j['n'] as String? ?? '',
        type: ParamType.values.firstWhere((t) => t.name == j['t'], orElse: () => ParamType.string),
        description: j['d'] as String? ?? '',
        required: j['r'] as bool? ?? true,
        enumValues: [...?(j['e'] as List?)?.cast<String>()],
      );
}

class ToolSpec {
  const ToolSpec({
    this.serverName = 'orders',
    this.name = 'get_order_status',
    this.description =
        'Look up an order\'s shipping status, carrier and ETA by order id. Use when a customer asks where an order is.',
    this.readOnly = true,
    this.destructive = false,
    this.params = const [
      ParamSpec(name: 'order_id', description: 'Order id in the format ORD-12345'),
      ParamSpec(
        name: 'detail',
        type: ParamType.enumeration,
        description: 'How much detail to return',
        required: false,
        enumValues: ['summary', 'full'],
      ),
    ],
  });

  final String serverName;
  final String name;
  final String description;
  final bool readOnly;
  final bool destructive;
  final List<ParamSpec> params;

  ToolSpec copyWith({
    String? serverName,
    String? name,
    String? description,
    bool? readOnly,
    bool? destructive,
    List<ParamSpec>? params,
  }) =>
      ToolSpec(
        serverName: serverName ?? this.serverName,
        name: name ?? this.name,
        description: description ?? this.description,
        readOnly: readOnly ?? this.readOnly,
        destructive: destructive ?? this.destructive,
        params: params ?? this.params,
      );

  Map<String, Object?> toJson() => {
        'server': serverName,
        'name': name,
        'desc': description,
        'ro': readOnly,
        'destr': destructive,
        'params': [for (final p in params) p.toJson()],
      };

  factory ToolSpec.fromJson(Object? j) {
    if (j is! Map) return const ToolSpec();
    return ToolSpec(
      serverName: j['server'] as String? ?? 'orders',
      name: j['name'] as String? ?? '',
      description: j['desc'] as String? ?? '',
      readOnly: j['ro'] as bool? ?? true,
      destructive: j['destr'] as bool? ?? false,
      params: [for (final p in (j['params'] as List? ?? const [])) ParamSpec.fromJson(p as Map)],
    );
  }
}

const _pythonKeywords = {
  'False', 'None', 'True', 'and', 'as', 'assert', 'async', 'await', 'break', 'class', 'continue',
  'def', 'del', 'elif', 'else', 'except', 'finally', 'for', 'from', 'global', 'if', 'import', 'in',
  'is', 'lambda', 'nonlocal', 'not', 'or', 'pass', 'raise', 'return', 'try', 'while', 'with', 'yield',
};
final _identifier = RegExp(r'^[a-z_][a-z0-9_]*$');

/// Builder-specific checks, plus the generic tool-schema linter run on the
/// generated JSON so both labs share the same rules.
LintResult validateSpec(ToolSpec spec) {
  final out = <Diagnostic>[];
  void add(Severity s, String rule, String msg) => out.add(Diagnostic(s, rule, msg));

  if (!_identifier.hasMatch(spec.serverName)) {
    add(Severity.warning, 'builder.server-name', 'Server name should be lowercase letters, digits, "_" or "-".');
  }
  if (!_identifier.hasMatch(spec.name)) {
    add(Severity.error, 'builder.tool-identifier',
        'Tool name must be a Python identifier in snake_case (it becomes the function name).');
  }
  if (spec.params.isEmpty) {
    add(Severity.tip, 'builder.no-params', 'No parameters — fine for "list everything" tools, rare otherwise.');
  }
  final seen = <String>{};
  for (final p in spec.params) {
    final label = p.name.isEmpty ? '(unnamed)' : p.name;
    if (!_identifier.hasMatch(p.name)) {
      add(Severity.error, 'builder.param-identifier', 'Parameter $label must be a snake_case identifier.');
    } else if (_pythonKeywords.contains(p.name)) {
      add(Severity.error, 'builder.param-keyword', 'Parameter "${p.name}" is a Python keyword.');
    }
    if (!seen.add(p.name)) {
      add(Severity.error, 'builder.param-duplicate', 'Parameter "${p.name}" is defined twice.');
    }
    if (p.type == ParamType.enumeration && p.enumValues.where((e) => e.trim().isNotEmpty).isEmpty) {
      add(Severity.error, 'builder.enum-values', 'Enum parameter $label needs at least one value.');
    }
  }
  if (spec.readOnly && spec.destructive) {
    add(Severity.warning, 'builder.hints', 'A tool cannot be both read-only and destructive.');
  }

  final lint = lintToolSchema(const JsonEncoder().convert(toolJson(spec)));
  // Avoid reporting a bad tool name twice.
  final nameReported = out.any((d) => d.rule == 'builder.tool-identifier');
  out.addAll(lint.diagnostics.where((d) => !(nameReported && d.rule.startsWith('tool.name'))));
  return LintResult(out);
}

Map<String, Object?> _paramSchema(ParamSpec p) {
  final s = <String, Object?>{};
  switch (p.type) {
    case ParamType.string:
      s['type'] = 'string';
    case ParamType.integer:
      s['type'] = 'integer';
    case ParamType.number:
      s['type'] = 'number';
    case ParamType.boolean:
      s['type'] = 'boolean';
    case ParamType.stringList:
      s['type'] = 'array';
      s['items'] = {'type': 'string'};
    case ParamType.enumeration:
      s['type'] = 'string';
      s['enum'] = [for (final e in p.enumValues) if (e.trim().isNotEmpty) e.trim()];
  }
  if (p.description.trim().isNotEmpty) s['description'] = p.description.trim();
  return s;
}

/// The tool as an MCP server lists it in `tools/list`.
Map<String, Object?> toolJson(ToolSpec spec) => {
      'name': spec.name,
      'description': spec.description.trim(),
      'inputSchema': {
        'type': 'object',
        'properties': {for (final p in spec.params) p.name: _paramSchema(p)},
        'required': [for (final p in spec.params) if (p.required) p.name],
        'additionalProperties': false,
      },
      'annotations': {
        'readOnlyHint': spec.readOnly,
        'destructiveHint': spec.destructive,
      },
    };

String toolJsonString(ToolSpec spec) => const JsonEncoder.withIndent('  ').convert(toolJson(spec));

String _pyString(String s) => jsonEncode(s); // JSON string escaping is valid Python

String _pyType(ParamSpec p) => switch (p.type) {
      ParamType.enumeration =>
        'Literal[${p.enumValues.where((e) => e.trim().isNotEmpty).map((e) => _pyString(e.trim())).join(', ')}]',
      _ => p.type.python,
    };

/// FastMCP (official Python SDK) server boilerplate for the tool.
String fastMcpPython(ToolSpec spec) {
  final needsLiteral = spec.params.any((p) => p.type == ParamType.enumeration);
  final ordered = [...spec.params.where((p) => p.required), ...spec.params.where((p) => !p.required)];
  final b = StringBuffer()
    ..writeln(needsLiteral ? 'from typing import Annotated, Literal' : 'from typing import Annotated')
    ..writeln()
    ..writeln('from mcp.server.fastmcp import FastMCP')
    ..writeln('from mcp.types import ToolAnnotations')
    ..writeln('from pydantic import Field')
    ..writeln()
    ..writeln('mcp = FastMCP(${_pyString(spec.serverName)})')
    ..writeln()
    ..writeln()
    ..writeln('@mcp.tool(annotations=ToolAnnotations('
        'readOnlyHint=${spec.readOnly ? 'True' : 'False'}, '
        'destructiveHint=${spec.destructive ? 'True' : 'False'}))');
  if (ordered.isEmpty) {
    b.writeln('def ${spec.name}() -> dict:');
  } else {
    b.writeln('def ${spec.name}(');
    for (final p in ordered) {
      final type = _pyType(p);
      final field = 'Field(description=${_pyString(p.description.trim())})';
      b.writeln(p.required
          ? '    ${p.name}: Annotated[$type, $field],'
          : '    ${p.name}: Annotated[$type | None, $field] = None,');
    }
    b.writeln(') -> dict:');
  }
  b
    ..writeln('    """${spec.description.trim().replaceAll('"""', "'''")}"""')
    ..writeln('    # Validate inputs, call your API with server-side credentials')
    ..writeln('    # (os.environ), and return a small JSON-serialisable dict.')
    ..writeln('    raise NotImplementedError')
    ..writeln()
    ..writeln()
    ..writeln('if __name__ == "__main__":')
    ..writeln('    mcp.run()  # stdio; mcp.run(transport="streamable-http") to serve remotely');
  return b.toString();
}
