class OfflineQueueModel {
  /// =====================================================
  /// BASIC INFO
  /// =====================================================

  final String id;

  final String type;

  final Map<String, dynamic> payload;

  /// =====================================================
  /// SYNC STATUS
  /// =====================================================

  final bool synced;

  /// True only when the server rejected the item for good (e.g. duplicate
  /// business). Temporary problems (no network, server down) are retried
  /// automatically and never set this.
  final bool failed;

  final bool processing;

  /// =====================================================
  /// RETRY SYSTEM
  /// =====================================================

  final int retryCount;

  final int maxRetries;

  /// =====================================================
  /// TIMESTAMPS
  /// =====================================================

  final String createdAt;

  final String? syncedAt;

  final String? lastAttemptAt;

  /// =====================================================
  /// ERROR INFO
  /// =====================================================

  final String? errorMessage;

  /// =====================================================
  /// CONSTRUCTOR
  /// =====================================================

  const OfflineQueueModel({
    required this.id,
    required this.type,
    required this.payload,
    required this.synced,
    required this.createdAt,
    this.failed = false,
    this.processing = false,
    this.retryCount = 0,
    this.maxRetries = 5,
    this.syncedAt,
    this.lastAttemptAt,
    this.errorMessage,
  });

  /// =====================================================
  /// FROM JSON
  /// =====================================================

  factory OfflineQueueModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return OfflineQueueModel(
      id: json["id"]?.toString() ?? "",
      type: json["type"]?.toString() ?? "unknown",
      payload: json["payload"] is Map
          ? Map<String, dynamic>.from(
              json["payload"],
            )
          : {},
      synced: json["synced"] ?? false,
      failed: json["failed"] ?? false,
      processing: json["processing"] ?? false,
      retryCount: json["retry_count"] ?? 0,
      maxRetries: json["max_retries"] ?? 5,
      createdAt:
          json["created_at"]?.toString() ?? DateTime.now().toIso8601String(),
      syncedAt: json["synced_at"]?.toString(),
      lastAttemptAt: json["last_attempt_at"]?.toString(),
      errorMessage: json["error_message"]?.toString(),
    );
  }

  /// =====================================================
  /// TO JSON
  /// =====================================================

  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "type": type,
      "payload": payload,
      "synced": synced,
      "failed": failed,
      "processing": processing,
      "retry_count": retryCount,
      "max_retries": maxRetries,
      "created_at": createdAt,
      "synced_at": syncedAt,
      "last_attempt_at": lastAttemptAt,
      "error_message": errorMessage,
    };
  }

  /// =====================================================
  /// COPY WITH
  /// =====================================================

  OfflineQueueModel copyWith({
    String? id,
    String? type,
    Map<String, dynamic>? payload,
    bool? synced,
    bool? failed,
    bool? processing,
    int? retryCount,
    int? maxRetries,
    String? createdAt,
    String? syncedAt,
    String? lastAttemptAt,
    String? errorMessage,
  }) {
    return OfflineQueueModel(
      id: id ?? this.id,
      type: type ?? this.type,
      payload: payload ?? this.payload,
      synced: synced ?? this.synced,
      failed: failed ?? this.failed,
      processing: processing ?? this.processing,
      retryCount: retryCount ?? this.retryCount,
      maxRetries: maxRetries ?? this.maxRetries,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  /// =====================================================
  /// MARK AS PROCESSING
  /// =====================================================

  OfflineQueueModel markProcessing() {
    return copyWith(
      processing: true,
      lastAttemptAt: DateTime.now().toIso8601String(),
    );
  }

  /// =====================================================
  /// MARK AS SUCCESS
  /// =====================================================

  OfflineQueueModel markSuccess() {
    return copyWith(
      synced: true,
      failed: false,
      processing: false,
      syncedAt: DateTime.now().toIso8601String(),
      errorMessage: null,
    );
  }

  /// =====================================================
  /// MARK AS FAILED
  /// =====================================================

  OfflineQueueModel markFailed(
    String error,
  ) {
    return copyWith(
      failed: true,
      processing: false,
      retryCount: retryCount + 1,
      errorMessage: error,
      lastAttemptAt: DateTime.now().toIso8601String(),
    );
  }

  /// =====================================================
  /// CAN RETRY
  /// =====================================================

  bool get canRetry {
    return retryCount < maxRetries;
  }

  /// After the quick retries are used up, try again at most every 10 minutes
  /// so a long outage never leaves an item stuck.
  bool get coolDownPassed {
    final last = DateTime.tryParse(lastAttemptAt ?? '');
    return last == null || DateTime.now().difference(last) >= const Duration(minutes: 10);
  }

  /// =====================================================
  /// IS COMPLETED
  /// =====================================================

  bool get isCompleted {
    return synced == true;
  }

  /// =====================================================
  /// IS PENDING
  /// =====================================================

  bool get isPending {
    return synced == false && processing == false;
  }

  /// =====================================================
  /// IS FAILED PERMANENTLY
  /// =====================================================

  bool get permanentlyFailed {
    return failed == true && retryCount >= maxRetries;
  }

  /// =====================================================
  /// IS IMAGE UPLOAD
  /// =====================================================

  bool get isImageUpload {
    return type == "upload_images";
  }

  /// =====================================================
  /// IS SERVICE CREATE
  /// =====================================================

  bool get isCreateService {
    return type == "create_service";
  }

  /// =====================================================
  /// IS ANSWER SAVE
  /// =====================================================

  bool get isSaveAnswer {
    return type == "save_answer";
  }

  /// =====================================================
  /// DEBUG STRING
  /// =====================================================

  @override
  String toString() {
    return '''
OfflineQueueModel(
  id: $id,
  type: $type,
  synced: $synced,
  failed: $failed,
  processing: $processing,
  retryCount: $retryCount,
  createdAt: $createdAt
)
''';
  }
}
