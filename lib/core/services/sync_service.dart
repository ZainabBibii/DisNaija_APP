// ignore_for_file: empty_catches

import 'dart:async';
import 'dart:io';

import 'package:uuid/uuid.dart';

import '../models/offline_queue_model.dart';

import 'api_service.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'local_storage_service.dart';
import '../utils/user_message.dart';

class SyncService {
  static const uuid = Uuid();

  /// Set when the server says the agent's login token has expired.
  /// Sync pauses (nothing is marked failed) until the agent logs in again.
  static bool _authExpired = false;
  static bool get authExpired => _authExpired;

  /// Call after a successful login.
  static void clearAuthExpired() {
    _authExpired = false;
  }

  /// Human-readable reason from any sync exception.
  static String describeError(Object e) {
    if (e is ApiHttpException) {
      if (e.isAuthExpired) {
        return "Your session has expired. Log in again to sync.";
      }
      if (e.serverMessage != null && e.serverMessage!.isNotEmpty) {
        return e.serverMessage!;
      }
      return "Server error (${e.statusCode}). It will be retried.";
    }
    if (e is SocketException || e is TimeoutException) {
      return "No connection to the server. It will be retried.";
    }
    return userMessage(e,
        fallback: "Could not sync this item. It will be retried.");
  }

  /// Agent pressed "Retry sync": give every failed item a fresh set of attempts.
  static Future<void> retryFailedItems() async {
    final queue = LocalStorageService.getPendingQueue();
    for (final raw in queue) {
      final item = OfflineQueueModel.fromJson(Map<String, dynamic>.from(raw));
      if (item.failed || item.retryCount > 0 || item.processing) {
        await LocalStorageService.updateQueueItem(
          OfflineQueueModel(
            id: item.id,
            type: item.type,
            payload: item.payload,
            synced: false,
            retryCount: 0,
            maxRetries: item.maxRetries,
            failed: false,
            processing: false,
            createdAt: item.createdAt,
            errorMessage: item.errorMessage,
          ).toJson(),
        );
      }
    }
    _authExpired = false;
    await startFullSync();
  }

  /// Last error recorded for the create_service item of [offlineServiceId].
  static String? lastErrorFor(String offlineServiceId) {
    for (final raw in LocalStorageService.getPendingQueue()) {
      final payload = raw["payload"];
      if (payload is Map &&
          payload["offline_service_id"]?.toString() == offlineServiceId &&
          raw["type"] == "create_service") {
        return raw["error_message"]?.toString();
      }
    }
    return null;
  }

  /// =====================================================
  /// GENERATE OFFLINE REFERENCE ID
  /// =====================================================

  static String generateOfflineReferenceId({
    required String? stateName,
    required String? lgaName,
    required String? categoryName,
  }) {
    final state =
        (stateName ?? "ST").replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();

    final lga =
        (lgaName ?? "LG").replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();

    final category = (categoryName ?? "SERVICE")
        .replaceAll(RegExp(r'[^A-Za-z]'), '')
        .toUpperCase();

    final statePart = state.length >= 2 ? state.substring(0, 2) : state;

    final lgaPart = lga.length >= 2 ? lga.substring(0, 2) : lga;

    final categoryPart =
        category.length >= 6 ? category.substring(0, 6) : category;

    final now = DateTime.now();

    final date = "${now.year}"
        "${now.month.toString().padLeft(2, '0')}"
        "${now.day.toString().padLeft(2, '0')}";

    final random = (10000 + (now.millisecond % 90000)).toString();

    return "$statePart/"
        "$lgaPart/"
        "$categoryPart/"
        "$date/"
        "$random";
  }

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  static void initialize() {
    ConnectivityService.connectionStream.listen(
      (connected) async {
        if (connected) {
          await startFullSync();
        }
      },
    );

    Future.delayed(
      const Duration(seconds: 3),
      () async {
        final online = await ConnectivityService.checkInternet();

        if (online) {
          await startFullSync();
        }
      },
    );
  }

  /// =====================================================
  /// FULL SYNC
  /// =====================================================

  static Future<void>? _fullSyncRun;

  /// Sends anything waiting, then downloads the dashboard data. Requests run
  /// side by side. A second call while one is running waits for that run
  /// instead of starting another.
  static Future<void> startFullSync() {
    return _fullSyncRun ??=
        _runFullSync().whenComplete(() => _fullSyncRun = null);
  }

  static Future<void> _runFullSync() async {
    try {
      if (!await ConnectivityService.checkInternet()) {
        return;
      }

      // Uploads first, so the dashboard below already includes them.
      await syncPendingQueue();

      await Future.wait([
        refreshDashboardCache(),
        refreshProfileCache(),
        refreshCategories(),
        refreshServices(),
        _quiet(ApiService.fetchRateChart),
      ]);

      await LocalStorageService.updateLastSyncTime();
    } catch (_) {}

    // Offline questions and fees: in the background, not on every refresh.
    unawaited(refreshQuestionnaireTemplates());
  }

  static Future<void> _quiet(Future<dynamic> Function() task) async {
    try {
      await task();
    } catch (_) {}
  }

  /// =====================================================
  /// QUEUE CREATE SERVICE
  /// =====================================================

  static Future<void> queueCreateService(
    Map<String, dynamic> payload,
  ) async {
    try {
      final offlineId = payload["offline_service_id"] ??
          "temp_${DateTime.now().millisecondsSinceEpoch}";

      final referenceId = generateOfflineReferenceId(
        stateName: payload["state_name"]?.toString(),
        lgaName: payload["lga_name"]?.toString(),
        categoryName: payload["category_name"]?.toString() ??
            payload["business_type"]?.toString(),
      );

      final updatedPayload = {
        ...payload,
        "offline_service_id": offlineId.toString(),
        "reference_id": referenceId,
      };

      /// SAVE OFFLINE SERVICE
      await LocalStorageService.addOfflineService(
        {
          ...updatedPayload,
          "id": offlineId.toString(),
          "status": "waiting_sync",
          "is_offline": true,
          "created_at": DateTime.now().toIso8601String(),
        },
      );

      /// =====================================================
      /// GENERATE OFFLINE BILLING
      /// =====================================================

      final ratingData = await _getOfflineRatingData(
        payload,
      );

      final billingAmount = ratingData["amount"];

      final billingRating = ratingData["rating"];

      await LocalStorageService.saveBilling(
        int.tryParse(
              offlineId.toString().replaceAll(
                    RegExp(r'[^0-9]'),
                    '',
                  ),
            ) ??
            DateTime.now().millisecondsSinceEpoch,
        {
          "service_id": offlineId,
          "reference_id": referenceId,
          "hotel_name": payload["business_name"] ?? "Offline Service",
          "business_name": payload["business_name"] ?? "Offline Service",

          /// IMPORTANT
          "rating": billingRating,

          /// IMPORTANT
          "amount": billingAmount,

          "star_category": billingRating,

          "issue_date": DateTime.now().toIso8601String().split("T").first,

          "due_date": DateTime.now()
              .add(const Duration(days: 7))
              .toIso8601String()
              .split("T")
              .first,

          "offline": true,
          "cached_offline": true,
        },
      );

      /// PREVENT DUPLICATES
      final queue = LocalStorageService.getPendingQueue();

      final exists = queue.any(
        (e) =>
            e["type"] == "create_service" &&
            e["payload"]?["offline_service_id"].toString() ==
                offlineId.toString(),
      );

      if (exists) {
        return;
      }

      final item = OfflineQueueModel(
        id: uuid.v4(),
        type: "create_service",
        payload: updatedPayload,
        synced: false,
        retryCount: 0,
        maxRetries: 3,
        failed: false,
        processing: false,
        createdAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.addToQueue(
        item.toJson(),
      );
    } catch (e) {}
  }

  /// =====================================================
  /// QUEUE ANSWER
  /// =====================================================

  static Future<void> queueAnswer(
    Map<String, dynamic> payload,
  ) async {
    try {
      await LocalStorageService.saveOfflineAnswer(
        payload,
      );

      final item = OfflineQueueModel(
        id: uuid.v4(),
        type: "save_answer",
        payload: payload,
        synced: false,
        retryCount: 0,
        maxRetries: 3,
        failed: false,
        processing: false,
        createdAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.addToQueue(
        item.toJson(),
      );
    } catch (e) {}
  }

  /// =====================================================
  /// QUEUE QUESTIONNAIRE SUBMISSION
  /// =====================================================

  static Future<void> queueQuestionnaireSubmission({
    required dynamic serviceId,
  }) async {
    try {
      final item = OfflineQueueModel(
        id: uuid.v4(),
        type: "submit_questionnaire",
        payload: {
          "service_id": serviceId,
        },
        synced: false,
        retryCount: 0,
        maxRetries: 3,
        failed: false,
        processing: false,
        createdAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.addToQueue(
        item.toJson(),
      );
    } catch (e) {}
  }

  /// =====================================================
  /// QUEUE IMAGE UPLOAD
  /// =====================================================

  static Future<void> queueImageUpload({
    required dynamic serviceId,
    required List<String> imagePaths,
  }) async {
    try {
      final payload = {
        "service_id": serviceId,
        "images": imagePaths,
      };

      await LocalStorageService.savePendingImageUpload(
        payload,
      );

      final item = OfflineQueueModel(
        id: uuid.v4(),
        type: "upload_images",
        payload: payload,
        synced: false,
        retryCount: 0,
        maxRetries: 3,
        failed: false,
        processing: false,
        createdAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.addToQueue(
        item.toJson(),
      );
    } catch (e) {}
  }

  /// =====================================================
  /// SYNC QUEUE
  /// =====================================================

  static Future<void> syncPendingQueue() async {
    try {
      final online = await ConnectivityService.checkInternet();

      if (!online) {
        return;
      }

      await _releaseOldFailures();

      final queue = LocalStorageService.getPendingQueue();

      if (queue.isEmpty) {
        return;
      }

      /// ============================================
      /// STEP 1
      /// CREATE SERVICES FIRST
      /// ============================================

      final createServices = queue
          .where(
            (e) => e["type"] == "create_service",
          )
          .toList();

      for (final raw in createServices) {
        if (_authExpired) return;
        await _processQueueItem(raw);
      }

      /// ============================================
      /// STEP 2
      /// SAVE ANSWERS
      /// ============================================

      final answers = queue
          .where(
            (e) => e["type"] == "save_answer",
          )
          .toList();

      for (final raw in answers) {
        if (_authExpired) return;
        await _processQueueItem(raw);
      }

      queue.where((e) => e["type"] == "save_dynamic_field").toList();

      final dynamicFields = queue
          .where(
            (e) => e["type"] == "save_dynamic_field",
          )
          .toList();

      for (final raw in dynamicFields) {
        if (_authExpired) return;
        await _processQueueItem(raw);
      }

      /// ============================================
      /// STEP 3
      /// SUBMIT QUESTIONNAIRE
      /// ============================================

      final submissions = queue
          .where(
            (e) => e["type"] == "submit_questionnaire",
          )
          .toList();

      for (final raw in submissions) {
        if (_authExpired) return;
        await _processQueueItem(raw);
      }

      /// ============================================
      /// STEP 4
      /// IMAGE UPLOADS
      /// ============================================

      final uploads = queue
          .where(
            (e) => e["type"] == "upload_images",
          )
          .toList();

      for (final raw in uploads) {
        if (_authExpired) return;
        await _processQueueItem(raw);
      }
    } catch (e) {}
  }

  /// Older app versions marked items "failed" after 3 temporary errors (for
  /// example while the server was redirecting API calls) and never retried
  /// them. Give those items one fresh start; real rejections come back as
  /// failed with the server's reason.
  static Future<void> _releaseOldFailures() async {
    const flag = "queue_failed_released_v2";
    if (LocalStorageService.get(flag) == true) return;

    for (final raw in LocalStorageService.getPendingQueue()) {
      if (raw["failed"] == true) {
        await LocalStorageService.updateQueueItem({
          ...Map<String, dynamic>.from(raw),
          "failed": false,
          "processing": false,
          "retry_count": 0,
        });
      }
    }
    await LocalStorageService.save(flag, true);
  }

  /// =====================================================
  /// PROCESS QUEUE ITEM
  /// =====================================================

  static Future<void> _processQueueItem(
    dynamic raw,
  ) async {
    final item = OfflineQueueModel.fromJson(
      Map<String, dynamic>.from(raw),
    );

    try {
      /// ALREADY SYNCED
      if (item.synced) {
        return;
      }

      /// REJECTED BY THE SERVER – waits for the agent (fix, retry or delete)
      if (item.failed) {
        return;
      }

      /// QUICK RETRIES USED UP – keep trying, but at most every 10 minutes
      if (item.retryCount >= item.maxRetries) {
        /// ONLY CHILD ITEMS CAN WAIT FOR MAPPING
        final canWaitForMapping = item.type == "save_answer" ||
            item.type == "submit_questionnaire" ||
            item.type == "upload_images";

        if (!canWaitForMapping && !item.coolDownPassed) {
          return;
        }
      }

      if (item.retryCount >= item.maxRetries &&
          (item.type == "save_answer" ||
              item.type == "submit_questionnaire" ||
              item.type == "upload_images")) {
        final localServiceId = item.payload["service_id"]?.toString();

        if (localServiceId == null) {
          return;
        }

        final mappedId = await _getMappedServiceId(
          localServiceId,
        );

        /// STILL NO MAPPING
        if (mappedId == null) {
          return;
        }

        final updatedPayload = _deepReplaceIds(
          item.payload,
          localServiceId,
          mappedId,
        );

        final resetItem = OfflineQueueModel(
          id: item.id,
          type: item.type,
          payload: updatedPayload,
          synced: false,
          retryCount: 0,
          maxRetries: item.maxRetries,
          failed: false,
          processing: false,
          createdAt: item.createdAt,
        );

        await LocalStorageService.updateQueueItem(
          resetItem.toJson(),
        );

        return;
      }

      final latestQueue = LocalStorageService.getPendingQueue();

      final latestRaw = latestQueue.firstWhere(
        (e) => e["id"].toString() == item.id.toString(),
        orElse: () => item.toJson(),
      );

      final latestItem = OfflineQueueModel.fromJson(
        Map<String, dynamic>.from(latestRaw),
      );

      final processingItem = latestItem.markProcessing();
      await LocalStorageService.updateQueueItem(
        processingItem.toJson(),
      );

      final refreshedQueue = LocalStorageService.getPendingQueue();

      final refreshedRaw = refreshedQueue.firstWhere(
        (e) => e["id"].toString() == item.id.toString(),
        orElse: () => item.toJson(),
      );

      final refreshedItem = OfflineQueueModel.fromJson(
        Map<String, dynamic>.from(refreshedRaw),
      );

      switch (refreshedItem.type) {
        case "create_service":
          await _syncCreateService(refreshedItem);
          break;

        case "save_answer":
          await _syncSaveAnswer(refreshedItem);
          break;

        case "save_dynamic_field":
          await _syncDynamicField(refreshedItem);
          break;

        case "submit_questionnaire":
          await _syncSubmitQuestionnaire(
            refreshedItem,
          );
          break;

        case "upload_images":
          await _syncImageUpload(refreshedItem);
          break;
      }

      final successItem = refreshedItem.markSuccess();

      await LocalStorageService.updateQueueItem(
        successItem.toJson(),
      );

      await LocalStorageService.removeQueueItem(
        item.id,
      );
    } catch (e) {
      final reason = describeError(e);

      /// EXPIRED LOGIN – keep the item exactly as it was (no retry used up)
      /// and pause syncing until the agent logs in again.
      if ((e is ApiHttpException && e.isAuthExpired) ||
          e.toString().contains("AUTH_EXPIRED")) {
        _authExpired = true;
        await LocalStorageService.updateQueueItem(
          item.copyWith(processing: false, errorMessage: reason).toJson(),
        );
        return;
      }

      /// CHILD ITEM WAITING FOR ITS SERVICE – not a real failure
      if (e.toString().contains("SERVICE NOT YET SYNCED")) {
        await LocalStorageService.updateQueueItem(
          item.copyWith(processing: false).toJson(),
        );
        return;
      }

      /// PERMANENT FAILURES
      /// (The server is idempotent now: re-sending a service this agent already
      /// created returns success, so "already exists" here means a different
      /// agent registered it, or the record was removed on the server.)
      final error = e.toString().toLowerCase();
      final code = e is ApiHttpException ? e.errorCode : null;

      // The server refused the business itself (missing details, e-mail of
      // another account type …): retrying cannot help, the agent must fix it.
      final rejectedBusiness = item.type == "create_service" &&
          (code == "VALIDATION" || code == "EMAIL_IN_USE");

      final permanentFailure = rejectedBusiness ||
          code == "DUPLICATE_BUSINESS" ||
          code == "SERVICE_NOT_FOUND" ||
          code == "FORBIDDEN" ||
          (code == null &&
              (error.contains("service not found") ||
                  error.contains("could not be found") ||
                  error.contains("foreign key") ||
                  error.contains("constraint fails")));

      /// A create_service rejected by the server is kept (marked failed, with
      /// the reason) so the agent can see why, fix or delete it – it is never
      /// silently thrown away.
      if (permanentFailure && item.type == "create_service") {
        await LocalStorageService.updateQueueItem(
          OfflineQueueModel(
            id: item.id,
            type: item.type,
            payload: item.payload,
            synced: false,
            retryCount: item.maxRetries,
            maxRetries: item.maxRetries,
            failed: true,
            processing: false,
            createdAt: item.createdAt,
            errorMessage: reason,
            lastAttemptAt: DateTime.now().toIso8601String(),
          ).toJson(),
        );
        return;
      }

      if (permanentFailure) {
        /// REMOVE FAILED ITEM
        await LocalStorageService.removeQueueItem(
          item.id,
        );

        /// REMOVE DEPENDENT ITEMS
        final offlineId = item.payload["offline_service_id"]?.toString();

        if (offlineId != null) {
          await _removeDependentQueueItems(
            offlineId,
          );
        }

        return;
      }

      /// TEMPORARY PROBLEM (network, server busy …) – stays pending and is
      /// retried automatically; the reason is kept so the agent can see it.
      final failedItem = OfflineQueueModel(
        id: item.id,
        type: item.type,
        payload: item.payload,
        synced: false,
        retryCount: item.retryCount + 1,
        maxRetries: item.maxRetries,
        failed: false,
        processing: false,
        createdAt: item.createdAt,
        errorMessage: reason,
        lastAttemptAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.updateQueueItem(
        failedItem.toJson(),
      );
    }
  }

  /// =====================================================
  /// SAVE ID MAPPING
  /// =====================================================

  static Future<void> _saveServiceMapping({
    required String localId,
    required dynamic serverId,
  }) async {
    try {
      final mappings = await LocalStorageService.getServiceIdMappings();

      mappings[localId] = serverId.toString();

      await LocalStorageService.saveServiceIdMappings(
        mappings,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// GET REAL SERVER ID
  /// =====================================================

  static Future<int?> _getMappedServiceId(
    dynamic serviceId,
  ) async {
    // Offline IDs are numbers too (timestamps), so a number alone does not
    // mean the server knows it: check the mapping / pending queue first.
    try {
      return await ApiService.serverServiceId(serviceId);
    } catch (_) {
      return null;
    }
  }

  /// =====================================================
  /// UPDATE ALL QUEUE IDS
  /// =====================================================

  /// =====================================================
  /// DEEP REPLACE IDS
  /// =====================================================

  static dynamic _deepReplaceIds(
    dynamic data,
    String localId,
    dynamic serverId,
  ) {
    /// MAP
    if (data is Map) {
      final updated = <String, dynamic>{};

      data.forEach((key, value) {
        /// REPLACE IDS
        if (key == "service_id" || key == "offline_service_id") {
          if (value.toString() == localId) {
            updated[key] = serverId;
          } else {
            updated[key] = value;
          }
        } else {
          updated[key] = _deepReplaceIds(
            value,
            localId,
            serverId,
          );
        }
      });

      return updated;
    }

    /// LIST
    if (data is List) {
      return data
          .map(
            (e) => _deepReplaceIds(
              e,
              localId,
              serverId,
            ),
          )
          .toList();
    }

    return data;
  }

  /// =====================================================
  /// UPDATE ALL QUEUE IDS
  /// =====================================================

  static Future<void> _replaceServiceIdsEverywhere({
    required String localId,
    required dynamic serverId,
  }) async {
    try {
      final queue = LocalStorageService.getPendingQueue();

      for (int i = 0; i < queue.length; i++) {
        final updatedItem = _deepReplaceIds(
          queue[i],
          localId,
          serverId,
        );

        queue[i] = updatedItem;
      }

      await LocalStorageService.save(
        LocalStorageService.queueKey,
        queue,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// REMOVE DEPENDENT QUEUE ITEMS
  /// =====================================================

  static Future<void> _removeDependentQueueItems(
    String serviceId,
  ) async {
    try {
      final queue = LocalStorageService.getPendingQueue();

      final filtered = queue.where((item) {
        final payload = Map<String, dynamic>.from(
          item["payload"] ?? {},
        );

        final payloadServiceId = payload["service_id"]?.toString();

        final offlineServiceId = payload["offline_service_id"]?.toString();

        return payloadServiceId != serviceId && offlineServiceId != serviceId;
      }).toList();

      await LocalStorageService.save(
        LocalStorageService.queueKey,
        filtered,
      );

      /// REMOVE OFFLINE ANSWERS
      final answers = LocalStorageService.getOfflineAnswers();

      final filteredAnswers = answers.where((e) {
        return e["service_id"]?.toString() != serviceId;
      }).toList();

      await LocalStorageService.save(
        LocalStorageService.offlineAnswersKey,
        filteredAnswers,
      );

      /// REMOVE IMAGE UPLOADS
      final uploads = LocalStorageService.getPendingImageUploads();

      final filteredUploads = uploads.where((e) {
        return e["service_id"]?.toString() != serviceId;
      }).toList();

      await LocalStorageService.save(
        "pending_image_uploads",
        filteredUploads,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// SYNC CREATE SERVICE
  /// =====================================================

  static Future<void> _syncCreateService(
    OfflineQueueModel item,
  ) async {
    final result = await ApiService.createService(
      item.payload,
      skipOfflineQueue: true,
    );

    if (result["status"] != true) {
      throw Exception(
        result["message"] ?? "CREATE SERVICE FAILED",
      );
    }

    final serverId = result["data"]?["service_id"] ??
        result["data"]?["id"] ??
        result["service_id"];

    if (serverId == null) {
      throw Exception(
        "SERVER ID NOT FOUND",
      );
    }

    final offlineId = item.payload["offline_service_id"].toString();

    /// SAVE MAPPING
    await _saveServiceMapping(
      localId: offlineId,
      serverId: serverId,
    );

    /// UPDATE ALL QUEUE IDS
    await _replaceServiceIdsEverywhere(
      localId: offlineId,
      serverId: serverId,
    );

    /// WAIT FOR STORAGE UPDATE
    await Future.delayed(
      const Duration(milliseconds: 500),
    );

    /// REMOVE OFFLINE SERVICE
    await LocalStorageService.removeOfflineService(
      offlineId,
    );

    /// SAVE DETAILS
    if (result["data"] != null) {
      await LocalStorageService.saveServiceDetails(
        int.tryParse(
              serverId.toString(),
            ) ??
            0,
        Map<String, dynamic>.from(
          result["data"],
        ),
      );
    }
  }

  static Future<void> _syncSaveAnswer(
    OfflineQueueModel item,
  ) async {
    final mappedId = await _getMappedServiceId(
      item.payload["service_id"],
    );

    if (mappedId == null) {
      throw Exception(
        "SERVICE NOT YET SYNCED",
      );
    }

    final payload = _deepReplaceIds(
      item.payload,
      item.payload["service_id"].toString(),
      mappedId,
    );

    await ApiService.saveAnswer(
      payload,
      skipOfflineQueue: true,
    );

    await LocalStorageService.removeOfflineAnswer(
      item.payload,
    );
  }

  /// =====================================================
  /// SYNC QUESTIONNAIRE
  /// =====================================================

  static Future<void> _syncSubmitQuestionnaire(
    OfflineQueueModel item,
  ) async {
    final mappedId = await _getMappedServiceId(
      item.payload["service_id"],
    );

    if (mappedId == null) {
      throw Exception(
        "SERVICE NOT YET SYNCED",
      );
    }

    await ApiService.submitQuestionnaire(
      mappedId,
    );
  }

  /// =====================================================
  /// SYNC IMAGE UPLOAD
  /// =====================================================

  static Future<void> _syncImageUpload(
    OfflineQueueModel item,
  ) async {
    final mappedId = await _getMappedServiceId(
      item.payload["service_id"],
    );

    if (mappedId == null) {
      throw Exception(
        "SERVICE NOT YET SYNCED",
      );
    }

    final imagePaths = List<String>.from(
      item.payload["images"] ?? [],
    );

    final files = <File>[];

    for (final path in imagePaths) {
      final file = File(path);

      if (await file.exists()) {
        files.add(file);
      }
    }

    if (files.isEmpty) {
      throw Exception(
        "NO VALID IMAGE FILES",
      );
    }

    await ApiService.uploadServiceImages(
      serviceId: mappedId,
      images: files,
      skipOfflineQueue: true,
    );

    await LocalStorageService.removePendingImageUpload(
      item.payload,
    );
  }

  /// =====================================================
  /// DELETE SERVICE COMPLETELY
  /// =====================================================

  static Future<void> deleteServiceCompletely(
    dynamic serviceId,
  ) async {
    try {
      final serviceIdString = serviceId.toString();

      /// Resolve the server id BEFORE the local mapping is removed below,
      /// otherwise offline-created services were never deleted on the server.
      final mappedId = await _getMappedServiceId(
        serviceIdString,
      );

      /// ============================================
      /// DELETE FROM SERVER FIRST (business + owner account)
      /// If the server refuses (approved / paid, offline …) nothing is
      /// removed locally and the reason is shown.
      /// ============================================

      if (mappedId != null) {
        if (!await ConnectivityService.checkInternet()) {
          throw Exception(
            "You are offline. Connect to the internet to delete this business.",
          );
        }
        await ApiService.deleteService(mappedId);
      }

      /// ============================================
      /// REMOVE QUEUE ITEMS
      /// ============================================

      final queue = LocalStorageService.getPendingQueue();

      queue.sort((a, b) {
        final aType = a["type"] ?? "";
        final bType = b["type"] ?? "";

        if (aType == "create_service") {
          return -1;
        }

        if (bType == "create_service") {
          return 1;
        }

        return 0;
      });

      final updatedQueue = queue.where((item) {
        final payload = Map<String, dynamic>.from(
          item["payload"] ?? {},
        );

        final payloadServiceId = payload["service_id"]?.toString() ?? "";

        final offlineId = payload["offline_service_id"]?.toString() ?? "";

        return payloadServiceId != serviceIdString &&
            offlineId != serviceIdString;
      }).toList();

      await LocalStorageService.save(
        LocalStorageService.queueKey,
        updatedQueue,
      );

      /// ============================================
      /// REMOVE OFFLINE SERVICE
      /// ============================================

      await LocalStorageService.removeOfflineService(
        serviceIdString,
      );

      /// ============================================
      /// REMOVE BILLING
      /// ============================================

      await LocalStorageService.remove(
        "billing_$serviceIdString",
      );

      /// ============================================
      /// REMOVE SERVICE DETAILS
      /// ============================================

      await LocalStorageService.remove(
        "service_details_$serviceIdString",
      );

      /// ============================================
      /// REMOVE ANSWERS
      /// ============================================

      final answers = LocalStorageService.getOfflineAnswers();

      final filteredAnswers = answers.where((e) {
        return e["service_id"]?.toString() != serviceIdString;
      }).toList();

      await LocalStorageService.save(
        LocalStorageService.offlineAnswersKey,
        filteredAnswers,
      );

      /// ============================================
      /// REMOVE IMAGE UPLOADS
      /// ============================================

      final uploads = LocalStorageService.getPendingImageUploads();

      final filteredUploads = uploads.where((e) {
        return e["service_id"]?.toString() != serviceIdString;
      }).toList();

      await LocalStorageService.save(
        "pending_image_uploads",
        filteredUploads,
      );

      /// ============================================
      /// REMOVE MAPPINGS
      /// ============================================

      final mappings = await LocalStorageService.getServiceIdMappings();

      mappings.remove(
        serviceIdString,
      );

      await LocalStorageService.saveServiceIdMappings(
        mappings,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// =====================================================
  /// GET OFFLINE RATE AMOUNT
  /// =====================================================

  static Future<Map<String, dynamic>> _getOfflineRatingData(
    Map<String, dynamic> payload,
  ) async {
    try {
      final cached = LocalStorageService.getRateChart();

      if (cached.isEmpty) {
        return {
          "amount": "0",
          "rating": 1,
        };
      }

      /// ============================================
      /// GET STAR CATEGORY
      /// ============================================

      dynamic starValue = payload["star_category"] ??
          payload["rating"] ??
          payload["application_rating"] ??
          payload["stars"] ??
          payload["hotel_rating"] ??
          payload["classification"];

      final parsed = int.tryParse(starValue?.toString() ?? "");

      if (parsed == null || parsed <= 0) {
        return {
          "amount": "0",
          "rating": 0,
        };
      }

      final category = parsed;

      /// ============================================
      /// FIND MATCH
      /// ============================================

      Map<String, dynamic>? match;

      for (final item in cached) {
        final row = Map<String, dynamic>.from(item);

        final possibleCategory = row["star_category"] ??
            row["rating"] ??
            row["stars"] ??
            row["star"] ??
            row["category"];

        final rowCategory = int.tryParse(
              possibleCategory.toString(),
            ) ??
            0;

        if (rowCategory == category) {
          match = row;
          break;
        }
      }

      /// ============================================
      /// NO MATCH
      /// ============================================

      if (match == null || match.isEmpty) {
        return {
          "amount": "0",
          "rating": category,
        };
      }

      /// ============================================
      /// GET AMOUNT
      /// ============================================

      final amount = ApiService.rateChartFee(match);

      return {
        "amount": amount.toStringAsFixed(2),
        "rating": category,
      };
    } catch (e) {
      return {
        "amount": "0",
        "rating": 1,
      };
    }
  }

  /// =====================================================
  /// QUEUE DYNAMIC FIELD
  /// =====================================================

  static Future<void> queueDynamicField(
    Map<String, dynamic> payload,
  ) async {
    try {
      final item = OfflineQueueModel(
        id: uuid.v4(),
        type: "save_dynamic_field",
        payload: payload,
        synced: false,
        retryCount: 0,
        maxRetries: 3,
        failed: false,
        processing: false,
        createdAt: DateTime.now().toIso8601String(),
      );

      await LocalStorageService.addToQueue(
        item.toJson(),
      );
    } catch (e) {}
  }

  /// =====================================================
  /// SYNC DYNAMIC FIELD
  /// =====================================================

  static Future<void> _syncDynamicField(
    OfflineQueueModel item,
  ) async {
    try {
      final originalServiceId = item.payload["service_id"];

      final mappedId = await _getMappedServiceId(
        originalServiceId,
      );

      if (mappedId == null) {
        throw Exception(
          "SERVICE NOT YET SYNCED",
        );
      }

      final payload = _deepReplaceIds(
        item.payload,
        originalServiceId.toString(),
        mappedId,
      );

      await ApiService.saveDynamicField(
        payload: payload,
        skipOfflineQueue: true,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// =====================================================
  /// REFRESH DASHBOARD
  /// =====================================================

  static Future<void> refreshDashboardCache() async {
    try {
      final token = await AuthService.getToken();

      if (token == null) {
        return;
      }

      final dashboard = await ApiService.fetchAgentDashboard(
        token,
      );

      await LocalStorageService.saveDashboard(
        dashboard,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// REFRESH PROFILE
  /// =====================================================

  static Future<void> refreshProfileCache() async {
    try {
      final token = await AuthService.getToken();

      if (token == null) {
        return;
      }

      final profile = await ApiService.getProfile(
        token,
      );

      await LocalStorageService.saveProfile(
        profile,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// REFRESH CATEGORIES
  /// =====================================================

  static Future<void> refreshCategories() async {
    try {
      final categories = await ApiService.fetchCategories();

      await LocalStorageService.saveCategories(
        categories,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// REFRESH SERVICES
  /// =====================================================

  /// Saves the rating questions and form fields of every category on the
  /// phone, so an agent can register and rate a business with no internet.
  static DateTime? _templatesSavedAt;
  static Future<void>? _templatesRun;

  static Future<void> refreshQuestionnaireTemplates({bool force = false}) {
    final fresh = _templatesSavedAt != null &&
        DateTime.now().difference(_templatesSavedAt!) <
            const Duration(hours: 6);
    if (fresh && !force) return Future.value();
    return _templatesRun ??=
        _saveTemplates().whenComplete(() => _templatesRun = null);
  }

  static Future<void> _saveTemplates() async {
    final ids = <int>[
      for (final raw in LocalStorageService.getCategories())
        if (int.tryParse((raw is Map ? raw["id"] : null)?.toString() ?? "")
            case final int id)
          id,
    ];
    // A few categories at a time, so the phone and server are not flooded.
    for (var i = 0; i < ids.length; i += 4) {
      await Future.wait([
        for (final id in ids.skip(i).take(4)) ...[
          _quiet(() => ApiService.fetchQuestionnaireTemplate(id)),
          _quiet(() => ApiService.fetchDynamicFields(id)),
        ],
      ]);
    }
    if (ids.isNotEmpty) _templatesSavedAt = DateTime.now();
  }

  static Future<void> refreshServices() async {
    try {
      final services = await ApiService.fetchServices();

      await LocalStorageService.saveServices(
        services,
      );
    } catch (e) {}
  }
}
