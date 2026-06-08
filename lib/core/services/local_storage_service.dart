
// ignore_for_file: empty_catches

import 'package:hive_flutter/hive_flutter.dart';

class LocalStorageService {
  /// =====================================================
  /// MAIN BOX
  /// =====================================================

  static late Box _box;

  /// =====================================================
  /// STORAGE KEYS
  /// =====================================================

  static const String dashboardKey = "dashboard_cache";

  static const String profileKey = "profile_cache";

  static const String servicesKey = "services_cache";

  static const String categoriesKey = "categories_cache";

  static const String statesKey = "states_cache";

  static const String lgasKey = "lgas_cache";

  static const String queueKey = "pending_queue";

  static const String offlineServicesKey = "offline_services";

  static const String offlineAnswersKey = "offline_answers";

  static const String pendingImagesKey = "pending_image_uploads";

  static const String nearbyServicesKey = "nearby_services_cache";

  static const String recommendedServicesKey = "recommended_services_cache";

  static const String syncTimeKey = "last_sync_time";

  static const String questionnaireDraftKey = "questionnaire_draft";

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  static Future<void> init() async {
    try {
      await Hive.initFlutter();

      _box = await Hive.openBox(
        "disnaija_offline_database",
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// GENERIC SAVE
  /// =====================================================

  static Future<void> save(
    String key,
    dynamic value,
  ) async {
    try {
      await _box.put(
        key,
        value,
      );
    } catch (e) {
    }
  }

  /// =====================================================
  /// GENERIC GET
  /// =====================================================

  static dynamic get(
    String key,
  ) {
    try {
      return _box.get(key);
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// DELETE
  /// =====================================================

  static Future<void> delete(
    String key,
  ) async {
    try {
      await _box.delete(key);
    } catch (e) {
    }
  }

  /// =====================================================
  /// CLEAR ALL STORAGE
  /// =====================================================

  static Future<void> clearAll() async {
    try {
      await _box.clear();

    } catch (e) {
    }
  }

  /// =====================================================
  /// SERVICE ID MAPPINGS
  /// =====================================================

  static const String serviceIdMappingsKey = "service_id_mappings";

  /// SAVE MAPPINGS
  static Future<void> saveServiceIdMappings(
    Map<String, dynamic> mappings,
  ) async {
    try {
      await save(
        serviceIdMappingsKey,
        mappings,
      );

    } catch (e) {
    }
  }

  /// GET MAPPINGS
  static Future<Map<String, dynamic>> getServiceIdMappings() async {
    try {
      final data = get(
        serviceIdMappingsKey,
      );

      if (data == null) {
        return {};
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return {};
    }
  }

  static Future<void> remove(
    String key,
  ) async {
    try {
      await _box.delete(key);

    } catch (e) {
    }
  }

  /// =====================================================
  /// TOTAL ITEMS
  /// =====================================================

  static int get totalStoredItems {
    return _box.length;
  }

  /// =====================================================
  /// DASHBOARD CACHE
  /// =====================================================

  static Future<void> saveDashboard(
    Map<String, dynamic> data,
  ) async {
    try {
      final dashboard = {
        ...data,
        "cached_at": DateTime.now().toIso8601String(),
      };

      await save(
        dashboardKey,
        dashboard,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getDashboard() {
    try {
      final data = get(dashboardKey);

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// MERGE OFFLINE SERVICES INTO DASHBOARD
  /// =====================================================

  static Future<void> mergeOfflineServicesIntoDashboard() async {
    try {
      final dashboard = getDashboard();

      if (dashboard == null) {
        return;
      }

      final history = List<dynamic>.from(
        dashboard["history"] ?? [],
      );

      final offlineServices = getOfflineServices();

      for (final service in offlineServices) {
        final alreadyExists = history.any(
          (e) =>
              e["id"].toString() == service["id"].toString() ||
              e["business_name"].toString().trim().toLowerCase() ==
                  service["business_name"].toString().trim().toLowerCase(),
        );

        if (!alreadyExists) {
          history.insert(
            0,
            service,
          );
        }
      }

      dashboard["history"] = history;

      await saveDashboard(
        dashboard,
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// OFFLINE SERVICES
  /// =====================================================

  static Future<void> addOfflineService(
    Map<String, dynamic> service,
  ) async {
    try {
      final services = getOfflineServices();

      services.insert(
        0,
        {
          ...service,
          "saved_offline_at": DateTime.now().toIso8601String(),
        },
      );

      await save(
        offlineServicesKey,
        services,
      );

      await mergeOfflineServicesIntoDashboard();

    } catch (e) {
    }
  }

  static List<dynamic> getOfflineServices() {
    try {
      final data = get(
        offlineServicesKey,
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  static Future<void> updateOfflineService(
    dynamic id,
    Map<String, dynamic> updatedData,
  ) async {
    try {
      final services = getOfflineServices();

      final index = services.indexWhere(
        (e) => e["id"].toString() == id.toString(),
      );

      if (index != -1) {
        services[index] = {
          ...services[index],
          ...updatedData,
        };

        await save(
          offlineServicesKey,
          services,
        );

      }
    } catch (e) {
    }
  }

  static Future<void> removeOfflineService(
    dynamic id,
  ) async {
    try {
      final services = getOfflineServices();

      services.removeWhere(
        (e) => e["id"].toString() == id.toString(),
      );

      await save(
        offlineServicesKey,
        services,
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// OFFLINE ANSWERS
  /// =====================================================

  static Future<void> saveOfflineAnswer(
    Map<String, dynamic> answer,
  ) async {
    try {
      final answers = getOfflineAnswers();

      answers.add(
        {
          ...answer,
          "saved_at": DateTime.now().toIso8601String(),
        },
      );

      await save(
        offlineAnswersKey,
        answers,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getOfflineAnswers() {
    try {
      final data = get(
        offlineAnswersKey,
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  static Future<void> removeOfflineAnswer(
    Map<String, dynamic> payload,
  ) async {
    try {
      final answers = getOfflineAnswers();

      answers.removeWhere(
        (e) =>
            e["service_id"].toString() == payload["service_id"].toString() &&
            e["question_id"].toString() == payload["question_id"].toString(),
      );

      await save(
        offlineAnswersKey,
        answers,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getAnswersForService(
    dynamic serviceId,
  ) {
    try {
      return getOfflineAnswers()
          .where(
            (e) => e["service_id"].toString() == serviceId.toString(),
          )
          .toList();
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// PENDING IMAGE UPLOADS
  /// =====================================================

  static Future<void> savePendingImageUpload(
    Map<String, dynamic> data,
  ) async {
    try {
      final uploads = getPendingImageUploads();

      uploads.add(
        {
          ...data,
          "saved_at": DateTime.now().toIso8601String(),
        },
      );

      await save(
        pendingImagesKey,
        uploads,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getPendingImageUploads() {
    try {
      final data = get(
        pendingImagesKey,
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  static Future<void> removePendingImageUpload(
    Map<String, dynamic> payload,
  ) async {
    try {
      final uploads = getPendingImageUploads();

      uploads.removeWhere(
        (e) => e["service_id"].toString() == payload["service_id"].toString(),
      );

      await save(
        pendingImagesKey,
        uploads,
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// CATEGORIES
  /// =====================================================

  static Future<void> saveCategories(
    List<dynamic> categories,
  ) async {
    try {
      await save(
        categoriesKey,
        categories,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getCategories() {
    try {
      final data = get(categoriesKey);

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// STATES
  /// =====================================================

  static Future<void> saveStates(
    List<dynamic> states,
  ) async {
    try {
      await save(
        statesKey,
        states,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getStates() {
    try {
      final data = get(statesKey);

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// LGAS
  /// =====================================================

  static Future<void> saveLgas(
    List<dynamic> lgas,
  ) async {
    try {
      await save(
        lgasKey,
        lgas,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getLgas() {
    try {
      final data = get(lgasKey);

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// SERVICES
  /// =====================================================

  static Future<void> saveServices(
    List<dynamic> services,
  ) async {
    try {
      await save(
        servicesKey,
        services,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getServices() {
    try {
      final data = get(servicesKey);

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// NEARBY SERVICES
  /// =====================================================

  static Future<void> saveNearbyServices(
    List<dynamic> services,
  ) async {
    try {
      await save(
        nearbyServicesKey,
        services,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getNearbyServices() {
    try {
      final data = get(
        nearbyServicesKey,
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// RECOMMENDED SERVICES
  /// =====================================================

  static Future<void> saveRecommendedServices(
    List<dynamic> services,
  ) async {
    try {
      await save(
        recommendedServicesKey,
        services,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getRecommendedServices() {
    try {
      final data = get(
        recommendedServicesKey,
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// PROFILE
  /// =====================================================

  static Future<void> saveProfile(
    Map<String, dynamic> profile,
  ) async {
    try {
      await save(
        profileKey,
        profile,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getProfile() {
    try {
      final data = get(profileKey);

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// SERVICE DETAILS
  /// =====================================================

  static Future<void> saveServiceDetails(
    int serviceId,
    Map<String, dynamic> data,
  ) async {
    try {
      await save(
        "service_details_$serviceId",
        data,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getServiceDetails(
    int serviceId,
  ) {
    try {
      final data = get(
        "service_details_$serviceId",
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// AGENT SERVICE DETAILS
  /// =====================================================

  static Future<void> saveAgentServiceDetails(
    int serviceId,
    Map<String, dynamic> data,
  ) async {
    try {
      await save(
        "agent_service_$serviceId",
        data,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getAgentServiceDetails(
    int serviceId,
  ) {
    try {
      final data = get(
        "agent_service_$serviceId",
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// BILLING
  /// =====================================================

  static Future<void> saveBilling(
    dynamic serviceId,
    Map<String, dynamic> data,
  ) async {
    try {
      await save(
        "billing_$serviceId",
        data,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getBilling(
    dynamic serviceId,
  ) {
    try {
      final data = get(
        "billing_$serviceId",
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// QUESTIONNAIRE
  /// =====================================================

  static String questionnaireKey(
    int serviceId,
  ) {
    return "questionnaire_$serviceId";
  }

  static String questionnaireTemplateKey(
    int categoryId,
  ) {
    return "questionnaire_template_$categoryId";
  }

  static Future<void> saveQuestionnaireTemplate(
    int categoryId,
    Map<String, dynamic> data,
  ) async {
    try {
      await save(
        questionnaireTemplateKey(categoryId),
        data,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getQuestionnaireTemplate(
    int categoryId,
  ) {
    try {
      final data = get(
        questionnaireTemplateKey(categoryId),
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// SAVE QUESTIONNAIRE

  static Future<void> saveQuestionnaire(
    int serviceId,
    Map<String, dynamic> data,
  ) async {
    try {
      final key = questionnaireKey(
        serviceId,
      );

      await save(
        key,
        data,
      );


      /// DEBUG
      get(key);

    } catch (e) {
    }
  }

  /// GET QUESTIONNAIRE

  static Map<String, dynamic>? getQuestionnaire(
    int serviceId,
  ) {
    try {
      final key = questionnaireKey(
        serviceId,
      );

      final data = get(
        key,
      );



      if (data == null) {
        return null;
      }

      if (data is Map) {
        return Map<String, dynamic>.from(
          data,
        );
      }

      return null;
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// ALL QUESTIONNAIRE CACHE
  /// =====================================================

  static Future<void> saveAllQuestionnaires(
    Map<String, dynamic> data,
  ) async {
    try {
      await save(
        "all_questionnaires_cache",
        data,
      );

    } catch (e) {
    }
  }

  static Map<String, dynamic>? getAllQuestionnaires() {
    try {
      final data = get(
        "all_questionnaires_cache",
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// DYNAMIC FIELDS
  /// =====================================================

  static Future<void> saveDynamicFields(
    int categoryId,
    List<dynamic> fields,
  ) async {
    try {
      await save(
        "dynamic_fields_$categoryId",
        fields,
      );

    } catch (e) {
    }
  }

  static List<dynamic> getDynamicFields(
    int categoryId,
  ) {
    try {
      final data = get(
        "dynamic_fields_$categoryId",
      );

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  /// =====================================================
  /// OFFLINE QUEUE
  /// =====================================================

  static List<dynamic> getPendingQueue() {
    try {
      final data = get(queueKey);

      if (data == null) {
        return [];
      }

      return List<dynamic>.from(
        data,
      );
    } catch (e) {

      return [];
    }
  }

  static Future<void> addToQueue(
    Map<String, dynamic> item,
  ) async {
    try {
      final queue = getPendingQueue();

      queue.add(item);

      await save(
        queueKey,
        queue,
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// UPDATE QUEUE ITEM
  /// =====================================================

  static Future<void> updateQueueItem(
    Map<String, dynamic> updatedItem,
  ) async {
    try {
      final queue = getPendingQueue();

      final index = queue.indexWhere(
        (item) => item["id"].toString() == updatedItem["id"].toString(),
      );

      if (index != -1) {
        queue[index] = updatedItem;

        await save(
          queueKey,
          queue,
        );

      }
    } catch (e) {
    }
  }

  static Future<void> removeQueueItem(
    String id,
  ) async {
    try {
      final queue = getPendingQueue();

      queue.removeWhere(
        (item) => item["id"].toString() == id.toString(),
      );

      await save(
        queueKey,
        queue,
      );

    } catch (e) {
    }
  }

  static Future<void> clearQueue() async {
    try {
      await save(
        queueKey,
        [],
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// LAST SYNC TIME
  /// =====================================================

  static Future<void> updateLastSyncTime() async {
    try {
      await save(
        syncTimeKey,
        DateTime.now().toIso8601String(),
      );
    } catch (e) {
    }
  }

  static String? getLastSyncTime() {
    try {
      return get(
        syncTimeKey,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// DEBUG STORAGE
  /// =====================================================

  static void printAllStorage() {
    try {
      // ignore: unused_local_variable
      for (final key in _box.keys) {

      }
    } catch (e) {
    }
  }

  static const String rateChartKey = "rate_chart";

  static Future<void> saveRateChart(
    List<dynamic> data,
  ) async {
    await save(
      rateChartKey,
      data,
    );
  }

  static List<dynamic> getRateChart() {
    final data = get(
      rateChartKey,
    );

    if (data == null || data is! List) {
      return [];
    }

    return List<dynamic>.from(
      data,
    );
  }
}
