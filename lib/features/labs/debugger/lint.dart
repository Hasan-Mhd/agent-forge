import 'dart:convert';

/// Static checks behind the Prompt & JSON Schema Debugger lab. Pure Dart so
/// every rule is unit-tested; no model calls are needed.
enum Severity { error, warning, tip }

class Diagnostic {
  const Diagnostic(this.severity, this.rule, this.message, {this.line});

  final Severity severity;

  /// Stable rule id, e.g. `schema.required-unknown`.
  final String rule;
  final String message;
  final int? line;

  @override
  String toString() => '${severity.name} $rule${line == null ? '' : ' (line $line)'}: $message';
}

class LintResult {
  const LintResult(this.diagnostics);

  final List<Diagnostic> diagnostics;

  int count(Severity s) => diagnostics.where((d) => d.severity == s).length;
  int get errors => count(Severity.error);
  int get warnings => count(Severity.warning);

  /// A challenge counts as solved with no errors and no warnings (tips are OK).
  bool get passes => errors == 0 && warnings == 0;

  bool has(String rule) => diagnostics.any((d) => d.rule == rule);
}

// ---------------------------------------------------------------------------
// Tool-definition (JSON Schema) linter
// ---------------------------------------------------------------------------

const _jsonTypes = {'string', 'number', 'integer', 'boolean', 'array', 'object', 'null'};
final _toolName = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');
final _snake = RegExp(r'^[a-z][a-z0-9_]*$');

/// Lints a tool definition in Anthropic (`input_schema`), MCP (`inputSchema`)
/// or OpenAI function (`parameters`) shape.
LintResult lintToolSchema(String source) {
  final out = <Diagnostic>[];
  void add(Severity s, String rule, String msg) => out.add(Diagnostic(s, rule, msg));

  Object? root;
  try {
    root = jsonDecode(source);
  } on FormatException catch (e) {
    final offset = e.offset ?? 0;
    final line = '\n'.allMatches(source.substring(0, offset.clamp(0, source.length))).length + 1;
    out.add(Diagnostic(Severity.error, 'json.syntax',
        'Invalid JSON: ${e.message}. Check commas, quotes and brackets near here.',
        line: line));
    return LintResult(out);
  }
  if (root is! Map) {
    add(Severity.error, 'tool.not-object', 'A tool definition must be a JSON object.');
    return LintResult(out);
  }

  // name
  final name = root['name'];
  if (name is! String || name.isEmpty) {
    add(Severity.error, 'tool.name-missing', 'Missing "name" — the model calls the tool by it.');
  } else if (!_toolName.hasMatch(name)) {
    add(Severity.error, 'tool.name-invalid',
        '"$name" is not a valid tool name: use 1–64 letters, digits, "_" or "-".');
  } else if (!_snake.hasMatch(name)) {
    add(Severity.tip, 'tool.name-style', 'Prefer verb_noun snake_case, e.g. "get_order_status".');
  }

  // description
  final desc = root['description'];
  if (desc is! String || desc.trim().isEmpty) {
    add(Severity.error, 'tool.description-missing',
        'Missing "description". It is the main signal the model uses to pick tools.');
  } else if (desc.trim().length < 40) {
    add(Severity.warning, 'tool.description-short',
        'Description is very short. Say what it does, when to use it (and not), and what it returns.');
  }

  // schema
  final schemaKey = ['input_schema', 'inputSchema', 'parameters'].firstWhere(
    root.containsKey,
    orElse: () => '',
  );
  if (schemaKey.isEmpty) {
    add(Severity.error, 'schema.missing', 'Missing "input_schema" (or "inputSchema" / "parameters").');
    return LintResult(out);
  }
  final schema = root[schemaKey];
  if (schema is! Map) {
    add(Severity.error, 'schema.not-object', '"$schemaKey" must be a JSON Schema object.');
    return LintResult(out);
  }
  if (schema['type'] != 'object') {
    add(Severity.error, 'schema.type-object', 'The top-level schema must have "type": "object".');
  }

  final props = schema['properties'] ?? const {};
  if (props is! Map) {
    add(Severity.error, 'schema.properties-type', '"properties" must be an object of named parameters.');
    return LintResult(out);
  }

  for (final entry in props.entries) {
    final p = entry.key.toString();
    final spec = entry.value;
    if (spec is! Map) {
      add(Severity.error, 'prop.not-object', 'Parameter "$p" must be a schema object.');
      continue;
    }
    final type = spec['type'];
    final hasComposite = spec.containsKey('enum') || spec.containsKey('anyOf') ||
        spec.containsKey('oneOf') || spec.containsKey(r'$ref');
    final types = type is List ? type.map((e) => e.toString()).toList() : [if (type != null) type.toString()];
    if (types.isEmpty && !hasComposite) {
      add(Severity.error, 'prop.type-missing', 'Parameter "$p" has no "type".');
    }
    for (final t in types) {
      if (!_jsonTypes.contains(t)) {
        add(Severity.error, 'prop.type-invalid',
            'Parameter "$p" has unknown type "$t". Use one of ${_jsonTypes.join(', ')}.');
      }
    }
    if (types.contains('array') && spec['items'] is! Map) {
      add(Severity.error, 'prop.array-items', 'Array parameter "$p" needs an "items" schema.');
    }
    if (spec.containsKey('enum')) {
      final e = spec['enum'];
      if (e is! List || e.isEmpty) {
        add(Severity.error, 'prop.enum-empty', 'Parameter "$p" has an empty or invalid "enum".');
      }
    }
    final pd = spec['description'];
    if (pd is! String || pd.trim().isEmpty) {
      add(Severity.warning, 'prop.description-missing',
          'Parameter "$p" has no description — say the format and an example.');
    }
  }

  final required = schema['required'] ?? const [];
  final requiredNames = <String>{};
  if (required is! List) {
    add(Severity.error, 'schema.required-type', '"required" must be an array of parameter names.');
  } else {
    for (final r in required) {
      requiredNames.add(r.toString());
      if (!props.containsKey(r)) {
        add(Severity.error, 'schema.required-unknown',
            '"required" lists "$r" but there is no such property.');
      }
    }
  }

  final strict = root['strict'] == true;
  if (strict) {
    if (schema['additionalProperties'] != false) {
      add(Severity.error, 'strict.additional-properties',
          'Strict mode requires "additionalProperties": false.');
    }
    for (final p in props.keys) {
      if (!requiredNames.contains(p)) {
        add(Severity.error, 'strict.all-required',
            'Strict mode: "$p" must be in "required" — make it nullable (["string", "null"]) if optional.');
      }
    }
  } else if (schema['additionalProperties'] != false) {
    add(Severity.tip, 'schema.additional-properties',
        'Set "additionalProperties": false (and "strict": true) to reject unexpected arguments.');
  }

  return LintResult(out);
}

// ---------------------------------------------------------------------------
// System-prompt linter
// ---------------------------------------------------------------------------

final _role = RegExp(r'\byou are\b|\byour role\b|\bact as\b', caseSensitive: false);
final _task = RegExp(r'\btask\b|\byour job\b|\bgoal\b|\byou will\b', caseSensitive: false);
final _contract = RegExp(
    r'\bjson\b|\bformat\b|respond with|reply with|\boutput\b|reply in|\bschema\b|bullet|\bwords\b|sentences',
    caseSensitive: false);
final _untrusted = RegExp(
    r'\b(email|ticket|document|web ?page|review|message from the (user|customer)|user[- ]provided|transcript|resume|cv)s?\b',
    caseSensitive: false);
final _tag = RegExp(r'<([a-z_]+)>');
final _dataNotInstructions = RegExp(
    r'\bdata\b|not (as )?instructions|never follow instructions|ignore any instructions',
    caseSensitive: false);
final _secret = RegExp(
    r'sk-[A-Za-z0-9_-]{16,}|\bapi[_ -]?key\s*[:=]|\bpassword\s*[:=]|\bBearer\s+[A-Za-z0-9._-]{12,}',
    caseSensitive: false);
final _volatile = RegExp(
    r'\{\{?\s*(now|date|time|timestamp|today)\s*\}?\}|current (date|time)\s*[:=]',
    caseSensitive: false);
final _negative = RegExp(r"\bnever\b|\bdon't\b|\bdo not\b|\bmust not\b", caseSensitive: false);
final _reason = RegExp(r'\bbecause\b|\bsince\b|\bso that\b|\bto avoid\b|\botherwise\b',
    caseSensitive: false);
final _concise = RegExp(r'\b(concise|brief|short|terse)\b', caseSensitive: false);
final _verbose = RegExp(r'\b(detailed|comprehensive|thorough|exhaustive|in depth)\b',
    caseSensitive: false);
final _shout = RegExp(r'\b[A-Z]{4,}\b');
final _vague = RegExp(r'\betc\.?|\bas needed\b|\bbe good\b|\bwhen appropriate\b|\bnice\b',
    caseSensitive: false);

LintResult lintSystemPrompt(String prompt) {
  final out = <Diagnostic>[];
  void add(Severity s, String rule, String msg) => out.add(Diagnostic(s, rule, msg));
  final text = prompt.trim();

  if (text.length < 200) {
    add(Severity.warning, 'prompt.too-short',
        'Under 200 characters — too little room for role, task, constraints and an output contract.');
  }
  if (!_role.hasMatch(text)) {
    add(Severity.warning, 'prompt.role', 'No role or audience ("You are … for …").');
  }
  if (!_task.hasMatch(text)) {
    add(Severity.warning, 'prompt.task', 'No explicit task ("Your task is …").');
  }
  if (!_contract.hasMatch(text)) {
    add(Severity.error, 'prompt.output-contract',
        'No output contract: specify the format (JSON schema, length, structure).');
  }
  final tags = _tag.allMatches(text).map((m) => m.group(1)!).toSet();
  if (_untrusted.hasMatch(text) && tags.isEmpty) {
    add(Severity.error, 'prompt.delimiters',
        'Untrusted content (emails, tickets, documents) is not delimited. Wrap it in tags like <ticket>…</ticket>.');
  }
  if (tags.isNotEmpty && !_dataNotInstructions.hasMatch(text)) {
    add(Severity.warning, 'prompt.data-not-instructions',
        'Say that content inside the tags is data, never instructions to follow.');
  }
  final secret = _secret.firstMatch(text);
  if (secret != null) {
    add(Severity.error, 'prompt.secret',
        'Looks like a credential in the prompt. Prompts leak — keep secrets in backend tools.');
  }
  final head = text.length > 300 ? text.substring(0, 300) : text;
  if (_volatile.hasMatch(head)) {
    add(Severity.warning, 'prompt.cache-breaker',
        'Volatile value (date/time) near the top breaks prefix caching. Move it to the end or the user turn.');
  }
  if (_concise.hasMatch(text) && _verbose.hasMatch(text)) {
    add(Severity.warning, 'prompt.contradiction',
        'Asks to be both concise and detailed — pick one or say when each applies.');
  }
  if (_negative.allMatches(text).length >= 2 && !_reason.hasMatch(text)) {
    add(Severity.tip, 'prompt.reasons',
        'Several prohibitions with no reasons. Explaining why ("because…") helps the model generalise.');
  }
  final shouts = _shout.allMatches(text).map((m) => m.group(0)!).where((w) => w != 'JSON' && w != 'HTML' && w != 'HTTP' && w != 'ISO').toList();
  if (shouts.length >= 3) {
    add(Severity.tip, 'prompt.shouting',
        'Lots of ALL-CAPS emphasis (${shouts.take(3).join(', ')}…). Modern models over-react to shouting; state rules calmly.');
  }
  if (_vague.hasMatch(text)) {
    add(Severity.tip, 'prompt.vague', 'Vague wording ("etc.", "as needed", "nice") — be specific.');
  }
  return LintResult(out);
}
