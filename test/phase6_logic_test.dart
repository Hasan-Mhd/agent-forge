import 'dart:convert';

import 'package:agent_forge/core/ai/byok.dart';
import 'package:agent_forge/core/ai/llm_client.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/curriculum/models.dart';
import 'package:agent_forge/data/persistence/settings_repository.dart';
import 'package:agent_forge/features/labs/debugger/live_run.dart';
import 'package:agent_forge/features/onboarding/recommendation.dart';
import 'package:agent_forge/features/projects/data/projects.dart';
import 'package:agent_forge/features/resources/resources_data.dart';
import 'package:agent_forge/features/resources/resources_screen.dart';
import 'package:agent_forge/features/search/search_index.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('resources', () {
    test('catalogue is complete and well-formed', () {
      expect(learningResources.length, greaterThanOrEqualTo(40));
      expect(learningResources.map((r) => r.id).toSet().length, learningResources.length);
      for (final r in learningResources) {
        expect(Uri.parse(r.url).scheme, 'https', reason: r.id);
        expect(r.module, inInclusiveRange(1, 8), reason: r.id);
        expect(r.description.length, greaterThan(40), reason: r.id);
      }
      for (final p in ResourcePlatform.values) {
        expect(learningResources.any((r) => r.platform == p), isTrue, reason: p.name);
      }
      for (var m = 1; m <= 8; m++) {
        expect(learningResources.any((r) => r.module == m), isTrue, reason: 'module $m');
      }
      // Udemy entries are clearly labelled search links.
      for (final r in learningResources.where((r) => r.platform == ResourcePlatform.udemy)) {
        expect(r.title, startsWith('Udemy search:'));
        expect(r.url, contains('/courses/search/'));
      }
    });

    test('spec-required resources are present', () {
      final titles = learningResources.map((r) => r.title).join(' | ');
      for (final must in [
        'AI Agents in LangGraph',
        'Multi AI Agent Systems with crewAI',
        'Building Systems with the ChatGPT API',
        'MCP: Build Rich-Context AI Apps with Anthropic',
        'Model Context Protocol documentation',
        'LangGraph documentation',
        'CrewAI documentation',
        'Pydantic AI documentation',
        'OpenAI Agents SDK documentation',
        'Google Agent Development Kit',
        'n8n documentation',
      ]) {
        expect(titles, contains(must));
      }
      for (final channel in ['Karpathy', 'LangChain', 'Ebbelaar', 'Cole Medin', 'Matt Williams', 'NetworkChuck', 'Anthropic', 'OpenAI']) {
        expect(learningResources.any((r) => r.platform == ResourcePlatform.youtube && r.title.contains(channel)),
            isTrue, reason: channel);
      }
    });

    test('filters combine', () {
      final free = filterResources(cost: ResourceCost.free);
      expect(free.every((r) => r.cost == ResourceCost.free), isTrue);
      final ytBeginner = filterResources(platforms: {ResourcePlatform.youtube}, level: Level.beginner);
      expect(ytBeginner, isNotEmpty);
      expect(ytBeginner.every((r) => r.platform == ResourcePlatform.youtube && r.level == Level.beginner), isTrue);
      expect(filterResources(query: 'langgraph').length, greaterThanOrEqualTo(3));
      expect(filterResources(queueOnly: true), isEmpty);
      expect(filterResources(queueOnly: true, bookmarks: {'res:doc-mcp'}).single.id, 'doc-mcp');
    });
  });

  group('search', () {
    test('index covers every content type', () {
      for (final k in SearchKind.values) {
        expect(searchIndex.any((e) => e.kind == k), isTrue, reason: k.name);
      }
      expect(searchIndex.where((e) => e.kind == SearchKind.lesson).length, 30);
    });

    test('ranks title matches first and requires every term', () {
      final hits = search('model context protocol');
      expect(hits, isNotEmpty);
      expect(hits.first.entry.title.toLowerCase(), contains('model context protocol'));
      expect(search('chunking reranking').first.entry.id, 'm4-l2');
      expect(search('zzqx nonexistent'), isEmpty);
      expect(search(' '), isEmpty);
      final idem = search('idempotency');
      expect(idem.map((h) => h.entry.kind).toSet(), containsAll([SearchKind.lesson, SearchKind.question]));
    });
  });

  group('onboarding recommendation', () {
    test('every level/role pair maps to real lessons and projects', () {
      for (final l in LearnerLevel.values) {
        for (final r in TargetRole.values) {
          final rec = recommendFor(l, r);
          expect(Curriculum.lessonById(rec.startLessonId), isNotNull);
          expect(rec.projectIds.every((id) => projectById(id) != null), isTrue);
          expect(rec.plan.length, 3);
        }
      }
      expect(recommendFor(LearnerLevel.newcomer, TargetRole.freelancer).startLessonId, 'm1-l1');
      expect(recommendFor(LearnerLevel.practitioner, TargetRole.agentEngineer).projectIds, ['p2', 'p4', 'p6']);
    });
  });

  group('LLM client (BYOK)', () {
    test('requests match each provider\'s API shape', () {
      final a = buildRequest(provider: LlmProvider.anthropic, model: 'm', apiKey: 'k', system: 's', user: 'u');
      expect(a.uri.toString(), 'https://api.anthropic.com/v1/messages');
      expect(a.headers['x-api-key'], 'k');
      expect(a.headers['anthropic-version'], isNotEmpty);
      expect(a.body['system'], 's');
      expect(a.body['messages'], [
        {'role': 'user', 'content': 'u'},
      ]);
      expect(a.body.containsKey('temperature'), isFalse);

      final o = buildRequest(provider: LlmProvider.openai, model: 'm', apiKey: 'k', system: 's', user: 'u');
      expect(o.headers['authorization'], 'Bearer k');
      expect((o.body['messages'] as List).first, {'role': 'system', 'content': 's'});

      final g = buildRequest(provider: LlmProvider.gemini, model: 'gemini-2.5-flash', apiKey: 'k', system: 's', user: 'u');
      expect(g.uri.path, '/v1beta/models/gemini-2.5-flash:generateContent');
      expect(g.headers['x-goog-api-key'], 'k');
      expect(g.uri.queryParameters, isEmpty, reason: 'key must not be in the URL');
    });

    test('responses parse and errors surface', () {
      expect(parseResponse(LlmProvider.anthropic, {
        'content': [
          {'type': 'text', 'text': 'Hello'},
        ],
      }), 'Hello');
      expect(parseResponse(LlmProvider.openai, {
        'choices': [
          {'message': {'content': 'Hi'}},
        ],
      }), 'Hi');
      expect(parseResponse(LlmProvider.gemini, {
        'candidates': [
          {'content': {'parts': [{'text': 'Yo'}]}},
        ],
      }), 'Yo');
      expect(() => parseResponse(LlmProvider.openai, {}), throwsA(isA<LlmException>()));
      expect(() => parseResponse(LlmProvider.anthropic, {'stop_reason': 'refusal', 'content': []}),
          throwsA(isA<LlmException>()));
      expect(errorMessage('{"error": {"message": "invalid x-api-key"}}'), 'invalid x-api-key');
    });

    test('client posts and maps HTTP errors', () async {
      late http.Request seen;
      final ok = LlmClient(MockClient((req) async {
        seen = req;
        return http.Response(jsonEncode({'content': [{'type': 'text', 'text': 'OK'}]}), 200);
      }));
      expect(
        await ok.complete(provider: LlmProvider.anthropic, model: '', apiKey: 'sk-ant-x', system: 's', user: 'u'),
        'OK',
      );
      expect((jsonDecode(seen.body) as Map)['model'], LlmProvider.anthropic.defaultModel);

      final bad = LlmClient(MockClient((_) async => http.Response('{"error":{"message":"bad key"}}', 401)));
      await expectLater(
        bad.complete(provider: LlmProvider.openai, model: 'x', apiKey: 'k', system: '', user: 'u'),
        throwsA(isA<LlmException>().having((e) => e.statusCode, 'status', 401)),
      );
      await expectLater(
        ok.complete(provider: LlmProvider.openai, model: 'x', apiKey: ' ', system: '', user: 'u'),
        throwsA(isA<LlmException>()),
      );
    });

    test('ByokNotifier stores keys only in the secret store', () async {
      SharedPreferences.setMockInitialValues({});
      final secrets = MemorySecretStore();
      final c = ProviderContainer(overrides: [secretStoreProvider.overrideWithValue(secrets)]);
      addTearDown(c.dispose);
      final s0 = await c.read(byokProvider.future);
      expect(s0.hasKey, isFalse);
      await c.read(byokProvider.notifier).saveKey('  sk-ant-secret  ');
      expect(c.read(byokProvider).value!.hasKey, isTrue);
      expect(await secrets.read(apiKeyStorageKey(LlmProvider.anthropic)), 'sk-ant-secret');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().any((k) => (prefs.get(k)?.toString() ?? '').contains('secret')), isFalse);

      await c.read(byokProvider.notifier).setProvider(LlmProvider.gemini);
      expect(c.read(byokProvider).value!.hasKey, isFalse, reason: 'keys are per provider');
      await c.read(byokProvider.notifier).setProvider(LlmProvider.anthropic);
      expect(c.read(byokProvider).value!.hasKey, isTrue);
      await c.read(byokProvider.notifier).removeKey();
      expect(await secrets.read(apiKeyStorageKey(LlmProvider.anthropic)), isNull);
    });

    test('live run fills the {ticket_text} slot', () {
      expect(liveMessages('Rules <ticket>{ticket_text}</ticket>', 'help'), ('Rules <ticket>help</ticket>', 'Handle the ticket above.'));
      expect(liveMessages('You are X', 'hello'), ('You are X', 'hello'));
    });
  });
}
