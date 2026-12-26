class PluginProposalValidationException implements Exception {
  final String code;
  final String message;

  const PluginProposalValidationException(this.code, this.message);

  @override
  String toString() => 'PluginProposalValidationException($code): $message';
}

/// Strictly validated transaction proposal sent by a sandboxed plugin.
/// Proposals NEVER mutate the main ledger without explicit user confirmation.
class PluginTransactionProposal {
  static const int maxIdempotencyKeyLength = 128;
  static const int maxTitleLength = 250;
  static const int maxNoteLength = 500;
  static const Set<String> allowedDirections = {'expense', 'income'};
  static const Set<String> allowedSpecialTypes = {'credit', 'debt'};

  final String idempotencyKey;
  final String title;
  final double amount;
  final String direction;
  final DateTime occurredAt;
  final String? walletId;
  final String? categoryId;
  final String? categoryHint;
  final String note;
  final String? specialType;
  final String? objectiveId;

  const PluginTransactionProposal({
    required this.idempotencyKey,
    required this.title,
    required this.amount,
    required this.direction,
    required this.occurredAt,
    this.walletId,
    this.categoryId,
    this.categoryHint,
    this.note = '',
    this.specialType,
    this.objectiveId,
  });

  bool get isIncome => direction == 'income';

  factory PluginTransactionProposal.fromMap(Map<String, dynamic> raw) {
    final rawKey = raw['idempotencyKey'];
    if (rawKey is! String) {
      throw const PluginProposalValidationException(
        'INVALID_PROPOSAL',
        'Thiếu idempotencyKey (chuỗi).',
      );
    }
    final idempotencyKey = rawKey.trim();
    if (idempotencyKey.isEmpty ||
        idempotencyKey.length > maxIdempotencyKeyLength) {
      throw const PluginProposalValidationException(
        'INVALID_IDEMPOTENCY_KEY',
        'idempotencyKey phải từ 1 đến $maxIdempotencyKeyLength ký tự.',
      );
    }

    final rawTitle = raw['title'];
    if (rawTitle is! String) {
      throw const PluginProposalValidationException(
        'INVALID_PROPOSAL',
        'Thiếu title (chuỗi).',
      );
    }
    final title = rawTitle.trim();
    if (title.isEmpty || title.length > maxTitleLength) {
      throw const PluginProposalValidationException(
        'INVALID_TITLE',
        'Tiêu đề giao dịch phải từ 1 đến $maxTitleLength ký tự.',
      );
    }

    final rawAmount = raw['amount'];
    final double? amount = rawAmount is num
        ? rawAmount.toDouble()
        : (rawAmount is String ? double.tryParse(rawAmount.trim()) : null);
    if (amount == null || !amount.isFinite || amount <= 0) {
      throw const PluginProposalValidationException(
        'INVALID_AMOUNT',
        'Số tiền đề xuất phải là số dương hữu hạn.',
      );
    }

    final rawDirection = raw['direction'];
    if (rawDirection is! String) {
      throw const PluginProposalValidationException(
        'INVALID_DIRECTION',
        'direction phải là "expense" hoặc "income".',
      );
    }
    final direction = rawDirection.trim().toLowerCase();
    if (!allowedDirections.contains(direction)) {
      throw PluginProposalValidationException(
        'INVALID_DIRECTION',
        'direction không hợp lệ ($direction). Chỉ chấp nhận "expense" hoặc "income".',
      );
    }

    final DateTime occurredAt = _parseOccurredAt(raw['occurredAt']);

    final rawNote = raw['note'];
    final String note = rawNote is String ? rawNote.trim() : '';
    if (note.length > maxNoteLength) {
      throw const PluginProposalValidationException(
        'INVALID_NOTE',
        'Ghi chú không được vượt quá $maxNoteLength ký tự.',
      );
    }

    final rawSpecialType = raw['specialType'];
    String? specialType;
    if (rawSpecialType != null) {
      if (rawSpecialType is! String) {
        throw const PluginProposalValidationException(
          'INVALID_SPECIAL_TYPE',
          'specialType phải là "credit", "debt" hoặc null.',
        );
      }
      final trimmed = rawSpecialType.trim().toLowerCase();
      if (trimmed.isNotEmpty) {
        if (!allowedSpecialTypes.contains(trimmed)) {
          throw PluginProposalValidationException(
            'INVALID_SPECIAL_TYPE',
            'specialType "$trimmed" không được hỗ trợ.',
          );
        }
        specialType = trimmed;
      }
    }

    return PluginTransactionProposal(
      idempotencyKey: idempotencyKey,
      title: title,
      amount: amount,
      direction: direction,
      occurredAt: occurredAt,
      walletId: _optionalTrimmedString(raw['walletId']),
      categoryId: _optionalTrimmedString(raw['categoryId']),
      categoryHint: _optionalTrimmedString(raw['categoryHint']),
      note: note,
      specialType: specialType,
      objectiveId: _optionalTrimmedString(raw['objectiveId']),
    );
  }

  static DateTime _parseOccurredAt(Object? raw) {
    if (raw == null) return DateTime.now();
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return DateTime.now();
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) return parsed;
    }
    throw const PluginProposalValidationException(
      'INVALID_DATE',
      'occurredAt phải là chuỗi ISO-8601 hoặc epoch milliseconds.',
    );
  }

  static String? _optionalTrimmedString(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  PluginTransactionProposal copyWith({
    String? idempotencyKey,
    String? title,
    double? amount,
    String? direction,
    DateTime? occurredAt,
    String? walletId,
    String? categoryId,
    String? categoryHint,
    String? note,
    String? specialType,
    String? objectiveId,
  }) {
    return PluginTransactionProposal(
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      direction: direction ?? this.direction,
      occurredAt: occurredAt ?? this.occurredAt,
      walletId: walletId ?? this.walletId,
      categoryId: categoryId ?? this.categoryId,
      categoryHint: categoryHint ?? this.categoryHint,
      note: note ?? this.note,
      specialType: specialType ?? this.specialType,
      objectiveId: objectiveId ?? this.objectiveId,
    );
  }

  Map<String, dynamic> toJson() => {
        'idempotencyKey': idempotencyKey,
        'title': title,
        'amount': amount,
        'direction': direction,
        'occurredAt': occurredAt.toIso8601String(),
        if (walletId != null) 'walletId': walletId,
        if (categoryId != null) 'categoryId': categoryId,
        if (categoryHint != null) 'categoryHint': categoryHint,
        'note': note,
        if (specialType != null) 'specialType': specialType,
        if (objectiveId != null) 'objectiveId': objectiveId,
      };
}
