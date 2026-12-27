/// App-wide thinking / reasoning effort level.
enum ThinkingEffort {
  minimal('minimal', 'Minimal'),
  low('low', 'Low'),
  medium('medium', 'Medium'),
  high('high', 'High'),
  max('max', 'Max');

  const ThinkingEffort(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static const ThinkingEffort defaultEffort = ThinkingEffort.medium;

  static ThinkingEffort fromStorage(String? value) {
    final normalized = value?.trim().toLowerCase();
    return ThinkingEffort.values.firstWhere(
      (e) => e.storageValue == normalized,
      orElse: () => defaultEffort,
    );
  }

  static ThinkingEffort? fromStorageOrNull(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final normalized = value.trim().toLowerCase();
    for (final effort in ThinkingEffort.values) {
      if (effort.storageValue == normalized) return effort;
    }
    return null;
  }

  /// Anthropic extended thinking token budget heuristic.
  int get anthropicBudgetTokens => switch (this) {
        ThinkingEffort.minimal => 1024,
        ThinkingEffort.low => 2048,
        ThinkingEffort.medium => 8192,
        ThinkingEffort.high => 16384,
        ThinkingEffort.max => 32768,
      };
}
