import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'llm_client.dart';

/// Where API keys live. Keys never go to Hive or SharedPreferences.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Android Keystore-backed storage.
class SecureSecretStore implements SecretStore {
  const SecureSecretStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

final secretStoreProvider = Provider<SecretStore>((ref) => const SecureSecretStore());

final httpClientProvider = Provider<http.Client>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
});

final llmClientProvider = Provider<LlmClient>((ref) => LlmClient(ref.watch(httpClientProvider)));

/// Non-secret BYOK settings (provider + model) plus whether a key is saved.
class ByokState {
  const ByokState({this.provider = LlmProvider.anthropic, this.model = '', this.hasKey = false});

  final LlmProvider provider;

  /// Empty = the provider's default model.
  final String model;
  final bool hasKey;

  String get effectiveModel => model.trim().isEmpty ? provider.defaultModel : model.trim();

  ByokState copyWith({LlmProvider? provider, String? model, bool? hasKey}) => ByokState(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        hasKey: hasKey ?? this.hasKey,
      );
}

String apiKeyStorageKey(LlmProvider p) => 'byok_key_${p.name}';

class ByokNotifier extends AsyncNotifier<ByokState> {
  static const _kProvider = 'byok_provider';
  static const _kModel = 'byok_model';

  SecretStore get _secrets => ref.read(secretStoreProvider);

  @override
  Future<ByokState> build() async {
    final prefs = await SharedPreferences.getInstance();
    final provider = LlmProvider.values.firstWhere(
      (p) => p.name == prefs.getString(_kProvider),
      orElse: () => LlmProvider.anthropic,
    );
    final key = await _secrets.read(apiKeyStorageKey(provider));
    return ByokState(
      provider: provider,
      model: prefs.getString(_kModel) ?? '',
      hasKey: key != null && key.isNotEmpty,
    );
  }

  Future<void> setProvider(LlmProvider p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProvider, p.name);
    await prefs.setString(_kModel, '');
    final key = await _secrets.read(apiKeyStorageKey(p));
    state = AsyncData(ByokState(provider: p, hasKey: key != null && key.isNotEmpty));
  }

  Future<void> setModel(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kModel, model.trim());
    state = AsyncData((state.value ?? const ByokState()).copyWith(model: model.trim()));
  }

  Future<void> saveKey(String key) async {
    final current = state.value ?? const ByokState();
    await _secrets.write(apiKeyStorageKey(current.provider), key.trim());
    state = AsyncData(current.copyWith(hasKey: key.trim().isNotEmpty));
  }

  Future<void> removeKey() async {
    final current = state.value ?? const ByokState();
    await _secrets.delete(apiKeyStorageKey(current.provider));
    state = AsyncData(current.copyWith(hasKey: false));
  }

  /// Sends one prompt with the saved key. Throws [LlmException] on failure.
  Future<String> run({required String system, required String user, int maxTokens = 1024}) async {
    final s = state.value ?? await future;
    final key = await _secrets.read(apiKeyStorageKey(s.provider));
    return ref.read(llmClientProvider).complete(
          provider: s.provider,
          model: s.effectiveModel,
          apiKey: key ?? '',
          system: system,
          user: user,
          maxTokens: maxTokens,
        );
  }
}

final byokProvider = AsyncNotifierProvider<ByokNotifier, ByokState>(ByokNotifier.new);
