import 'package:flutter/material.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/services/sync_service.dart';
import '../../../core/utils/user_message.dart';
import '../../../core/widgets/offline_banner.dart';
import 'billing_summary_screen.dart';
import 'classification_screen.dart';
import 'upload_images_screen.dart';

/// Details of one registered business with its progress:
/// 1. Business details  2. Rating questionnaire  3. Photos  4. Billing.
/// "Continue" opens the first unfinished step; any step can be opened directly.
class ServiceDetailScreen extends StatefulWidget {
  /// The dashboard history item (server or offline).
  final Map<String, dynamic> item;

  const ServiceDetailScreen({super.key, required this.item});

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _Section {
  final String title;
  final int firstIndex;
  int total = 0;
  int answered = 0;

  _Section(this.title, this.firstIndex);
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  static const _doneStatuses = {"submitted", "approved", "onboarded", "rejected", "suspended"};

  bool loading = true;
  bool isOffline = !ConnectivityService.isOnline;

  final List<Map<String, dynamic>> questions = [];
  final List<_Section> sections = [];

  late int serviceId;
  late int categoryId;
  late bool isOfflineService;

  @override
  void initState() {
    super.initState();
    final rawId = widget.item["id"]?.toString() ?? "";
    serviceId = int.tryParse(rawId) ?? int.tryParse(rawId.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    categoryId = int.tryParse(widget.item["category_id"]?.toString() ?? "") ?? 0;
    isOfflineService = widget.item["offline"] == true;
    _load();
  }

  // ---------------------------------------------------------------- data

  String get status => (widget.item["status"] ?? "").toString().toLowerCase();

  Map<String, dynamic> get payload =>
      widget.item["payload"] is Map ? Map<String, dynamic>.from(widget.item["payload"]) : const {};

  dynamic field(String key) => widget.item[key] ?? payload[key];

  List<dynamic> get _queue => LocalStorageService.getPendingQueue();

  bool _queued(String type) => _queue.any((e) =>
      e is Map &&
      e["type"] == type &&
      (e["payload"]?["service_id"]?.toString() == serviceId.toString()));

  bool get questionnaireSubmitted =>
      _doneStatuses.contains(status) || _queued("submit_questionnaire");

  bool get photosDone =>
      (int.tryParse(widget.item["image_count"]?.toString() ?? "") ?? 0) > 0 ||
      (widget.item["thumbnail"]?.toString().isNotEmpty ?? false) ||
      _queued("upload_images");

  bool get canEditAnswers => !questionnaireSubmitted;

  bool syncing = false;

  bool deleting = false;

  /// Pending and waiting-to-sync businesses can be deleted (not once submitted).
  bool get canDelete =>
      const {"pending", "sync_failed", "draft", ""}.contains(status) &&
      !_doneStatuses.contains(status);

  Future<void> _confirmDelete() async {
    final name = orNotAvailable(field("business_name"));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_forever, color: Colors.red, size: 36),
        title: const Text("Delete this business?"),
        content: Text(
          "\"$name\" will be deleted with its answers and photos"
          "${isOfflineService ? " saved on this phone" : ""}, "
          "and the business owner account created for it will be deleted too.\n\n"
          "This cannot be undone.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => deleting = true);
    try {
      await SyncService.deleteServiceCompletely(widget.item["id"]);
      if (!mounted) return;
      _snack("Business deleted.");
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => deleting = false);
      _snack(userMessage(e, fallback: "The business could not be deleted. Please try again."));
    }
  }

  /// The queued "register this business" item, while it has not synced.
  Map<String, dynamic>? get _createItem {
    for (final e in _queue) {
      if (e is Map &&
          e["type"] == "create_service" &&
          e["payload"]?["offline_service_id"]?.toString() == serviceId.toString()) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  Future<void> _syncNow() async {
    if (syncing) return;
    if (!await ConnectivityService.checkInternet()) {
      _snack("You are offline. It will sync automatically when you are back online.");
      return;
    }
    setState(() => syncing = true);
    try {
      await SyncService.retryFailedItems();
      await SyncService.syncPendingQueue();
    } catch (_) {}
    if (!mounted) return;
    setState(() => syncing = false);

    final item = _createItem;
    if (item == null) {
      _snack("Synced successfully.");
      Navigator.pop(context, true);
      return;
    }
    final reason = item["error_message"]?.toString() ?? "";
    _snack(reason.isEmpty ? "Not synced yet. It will try again automatically." : reason);
    setState(() {});
  }

  Future<void> _editDetails() async {
    final item = _createItem;
    if (item == null) return;
    final data = Map<String, dynamic>.from(item["payload"] ?? {});
    const fields = {
      "business_name": "Business name",
      "contact_person": "Contact person",
      "email": "Business owner e-mail",
      "phone": "Phone",
      "address": "Address",
    };
    final controllers = {
      for (final k in fields.keys) k: TextEditingController(text: data[k]?.toString() ?? ""),
    };
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text("Fix business details",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                const Text(
                  "Correct the details below, then save to sync again. "
                  "The owner e-mail must be the business owner's own address.",
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 14),
                for (final entry in fields.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: controllers[entry.key],
                      keyboardType: entry.key == "email"
                          ? TextInputType.emailAddress
                          : entry.key == "phone"
                              ? TextInputType.phone
                              : TextInputType.text,
                      decoration: InputDecoration(
                        labelText: entry.value,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (v) {
                        final text = v?.trim() ?? "";
                        if (text.isEmpty) return "${entry.value} is required";
                        if (entry.key == "email" &&
                            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                          return "Enter a valid e-mail address";
                        }
                        return null;
                      },
                    ),
                  ),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() == true) Navigator.pop(ctx, true);
                  },
                  child: const Text("Save and sync"),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true) return;
    for (final k in fields.keys) {
      data[k] = controllers[k]!.text.trim();
    }
    await LocalStorageService.updateQueueItem({
      ...item,
      "payload": data,
      "failed": false,
      "processing": false,
      "retry_count": 0,
      "error_message": null,
    });
    widget.item["business_name"] = data["business_name"];
    widget.item["payload"] = data;
    widget.item["status"] = "pending";
    if (!mounted) return;
    setState(() {});
    await _syncNow();
  }

  int get answeredCount {
    if (questions.isNotEmpty) return questions.where(_isAnswered).length;
    return int.tryParse(widget.item["answered_count"]?.toString() ?? "") ?? 0;
  }

  int get questionCount {
    if (questions.isNotEmpty) return questions.length;
    return int.tryParse(widget.item["question_count"]?.toString() ?? "") ?? 0;
  }

  static bool _isAnswered(Map<String, dynamic> q) {
    final saved = q["saved_answer"];
    if (saved is! Map) return false;
    final type = q["question_type"] ?? "";
    if (type == "facility" || type == "multi_choice") {
      return (saved["selected_option_ids"] as List?)?.isNotEmpty == true;
    }
    if (type == "text") {
      return (saved["answer_text"] ?? "").toString().trim().isNotEmpty;
    }
    return saved["selected_option_id"] != null;
  }

  Future<void> _load() async {
    setState(() => loading = true);

    Map<String, dynamic>? data;
    if (!isOfflineService) {
      try {
        data = await ApiService.getQuestionnaire(serviceId);
      } catch (_) {}
    }
    if (data == null && categoryId > 0) {
      try {
        data = await ApiService.fetchQuestionnaireTemplate(categoryId);
      } catch (_) {}
    }

    questions.clear();
    sections.clear();

    final rawSections = (data?["sections"] as List?) ?? const [];
    for (final rawSection in rawSections) {
      if (rawSection is! Map) continue;
      final section = _Section(
        (rawSection["title"] ?? "Section ${sections.length + 1}").toString(),
        questions.length,
      );
      for (final q in (rawSection["questions"] as List?) ?? const []) {
        if (q is Map) questions.add(Map<String, dynamic>.from(q));
      }
      section.total = questions.length - section.firstIndex;
      if (section.total > 0) sections.add(section);
    }

    // Answers saved on this phone (draft + not yet synced) are the newest.
    final byId = {for (final q in questions) q["id"].toString(): q};
    final draft = await ApiService.getDraftLocally();
    if (draft != null && draft["questionnaire_service_id"]?.toString() == serviceId.toString()) {
      for (final a in (draft["answers"] as List?) ?? const []) {
        if (a is Map && a["saved_answer"] is Map) {
          byId[a["question_id"].toString()]?["saved_answer"] = Map<String, dynamic>.from(a["saved_answer"]);
        }
      }
    }
    for (final raw in LocalStorageService.getOfflineAnswers()) {
      if (raw is! Map || raw["service_id"]?.toString() != serviceId.toString()) continue;
      final q = byId[raw["question_id"].toString()];
      if (q == null) continue;
      final saved = <String, dynamic>{};
      for (final k in const ["selected_option_id", "selected_option_ids", "answer_text"]) {
        if (raw.containsKey(k)) saved[k] = raw[k];
      }
      if (saved.isNotEmpty) q["saved_answer"] = saved;
    }

    for (final section in sections) {
      section.answered = questions
          .sublist(section.firstIndex, section.firstIndex + section.total)
          .where(_isAnswered)
          .length;
    }

    if (!mounted) return;
    setState(() {
      loading = false;
      isOffline = !ConnectivityService.isOnline;
    });
  }

  // ---------------------------------------------------------- navigation

  int get _firstUnanswered {
    final i = questions.indexWhere((q) => !_isAnswered(q));
    return i < 0 ? 0 : i;
  }

  Future<void> _openQuestionnaire([int? index]) async {
    if (categoryId <= 0) {
      _snack("This business has no category, so its questions cannot be opened.");
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClassificationScreen(
          serviceId: serviceId,
          categoryId: categoryId,
          offlineServiceId: isOfflineService ? serviceId : null,
          initialQuestionIndex: index ?? _firstUnanswered,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openPhotos() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UploadImagesScreen(
          serviceId: serviceId,
          offlineServiceId: isOfflineService ? serviceId : null,
        ),
      ),
    );
    if (mounted) _load();
  }

  void _openBilling() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BillingSummaryScreen(serviceId: serviceId)),
    );
  }

  void _continue() {
    if (!questionnaireSubmitted) {
      _openQuestionnaire();
    } else if (!photosDone) {
      _openPhotos();
    } else {
      _openBilling();
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // ------------------------------------------------------------------ UI

  ({String text, Color color}) get _badge {
    switch (status) {
      case "pending":
        return (text: isOfflineService ? "Waiting to sync" : "Pending", color: Colors.orange);
      case "sync_failed":
        return (text: "Sync failed", color: Colors.red);
      case "submitted":
        return (text: "Submitted", color: Colors.blue);
      case "approved":
        return (text: "Approved", color: Colors.green);
      case "onboarded":
        return (text: "Onboarded", color: Colors.green);
      case "rejected":
        return (text: "Rejected", color: Colors.red);
      default:
        return (text: status.isEmpty ? "Pending" : status[0].toUpperCase() + status.substring(1), color: Colors.grey);
    }
  }

  String get _continueLabel {
    if (!questionnaireSubmitted) {
      return answeredCount == 0 ? "Start rating questions" : "Continue rating questions";
    }
    if (!photosDone) return "Continue: add photos";
    return "View billing summary";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final badge = _badge;
    final name = orNotAvailable(field("business_name"));
    final syncError = widget.item["sync_error"]?.toString() ?? "";

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        title: const Text("Business details"),
        actions: [
          IconButton(tooltip: "Refresh", icon: const Icon(Icons.refresh), onPressed: _load),
          if (canDelete)
            IconButton(
              tooltip: "Delete business",
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: deleting ? null : _confirmDelete,
            ),
        ],
      ),
      body: Column(
        children: [
          OfflineBanner(isOffline: isOffline),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(name,
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: badge.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(badge.text,
                                  style: TextStyle(color: badge.color, fontWeight: FontWeight.w700, fontSize: 12)),
                            ),
                          ],
                        ),
                        if (status == "sync_failed" && syncError.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(syncError, style: const TextStyle(color: Colors.red, fontSize: 13)),
                        ],
                        if (isOfflineService && status != "sync_failed") ...[
                          const SizedBox(height: 10),
                          Text(
                            "Saved on this phone. It will be sent automatically when you are online.",
                            style: TextStyle(fontSize: 13, color: colors.onSurface.withValues(alpha: 0.65)),
                          ),
                        ],
                        const Divider(height: 26),
                        _info("Category", field("category_name") ?? field("business_type")),
                        _info("Location", [field("lga_name"), field("state_name")]
                            .where((v) => v != null && v.toString().trim().isNotEmpty)
                            .join(", ")),
                        _info("Address", field("address")),
                        _info("Reference", field("invoice_number") ?? field("reference_id")),
                        if ((double.tryParse(field("rating")?.toString() ?? "") ?? 0) > 0)
                          _info("Rating", "${field("rating")} ★"),
                        _info("Registered", _date(field("created_at") ?? widget.item["offline_created_at"])),
                      ],
                    ),
                  ),
                  if (_createItem != null) ...[
                    const SizedBox(height: 14),
                    _syncCard(),
                  ],
                  const SizedBox(height: 18),
                  const Text("Progress", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  _card(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        _step(
                          number: 1,
                          title: "Business details",
                          subtitle: "Saved",
                          done: true,
                        ),
                        _step(
                          number: 2,
                          title: "Rating questions",
                          subtitle: loading
                              ? "Loading…"
                              : questionnaireSubmitted
                                  ? "Submitted"
                                  : questionCount == 0
                                      ? "Questions are not saved on this phone yet. Go online and tap Refresh."
                                      : "$answeredCount of $questionCount answered",
                          done: questionnaireSubmitted,
                          current: !questionnaireSubmitted,
                          progress: questionCount == 0 || questionnaireSubmitted
                              ? null
                              : answeredCount / questionCount,
                          onTap: canEditAnswers ? () => _openQuestionnaire() : null,
                        ),
                        if (canEditAnswers && sections.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(62, 0, 14, 8),
                            child: Column(
                              children: [
                                for (final s in sections)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      s.answered == s.total ? Icons.check_circle : Icons.radio_button_unchecked,
                                      size: 20,
                                      color: s.answered == s.total ? Colors.green : colors.outline,
                                    ),
                                    title: Text(s.title),
                                    subtitle: Text("${s.answered} of ${s.total} answered"),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => _openQuestionnaire(s.firstIndex),
                                  ),
                              ],
                            ),
                          ),
                        _step(
                          number: 3,
                          title: "Photos",
                          subtitle: photosDone
                              ? (_queued("upload_images") ? "Saved, waiting to sync" : "Uploaded")
                              : questionnaireSubmitted
                                  ? "Add photos of the business"
                                  : "Available after the rating questions",
                          done: photosDone,
                          current: questionnaireSubmitted && !photosDone,
                          onTap: questionnaireSubmitted ? _openPhotos : null,
                        ),
                        _step(
                          number: 4,
                          title: "Billing summary",
                          subtitle: questionnaireSubmitted
                              ? "View, save or share the bill"
                              : "Available after the rating questions",
                          done: questionnaireSubmitted && photosDone,
                          onTap: questionnaireSubmitted ? _openBilling : null,
                          last: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff1EA7D7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: loading ? null : _continue,
                      icon: Icon(questionnaireSubmitted && photosDone ? Icons.receipt_long : Icons.play_arrow),
                      label: Text(_continueLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (canDelete) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: deleting ? null : _confirmDelete,
                        icon: deleting
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.delete_outline),
                        label: Text(deleting ? "Deleting…" : "Delete business"),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _syncCard() {
    final item = _createItem!;
    final failed = item["failed"] == true;
    final reason = item["error_message"]?.toString() ?? "";
    final color = failed ? Colors.red : Colors.orange;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(failed ? Icons.error_outline : Icons.cloud_upload_outlined, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  failed ? "The server did not accept this business" : "Waiting to sync",
                  style: TextStyle(fontWeight: FontWeight.bold, color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reason.isNotEmpty
                ? reason
                : "It is saved on this phone and will be sent automatically when you are online.",
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: syncing ? null : _syncNow,
                icon: syncing
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync),
                label: Text(syncing ? "Syncing…" : "Sync now"),
              ),
              OutlinedButton.icon(
                onPressed: syncing ? null : _editDetails,
                icon: const Icon(Icons.edit),
                label: const Text("Fix details"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }

  Widget _info(String label, dynamic value) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: TextStyle(color: colors.onSurface.withValues(alpha: 0.6))),
          ),
          Expanded(child: Text(orNotAvailable(value), style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _step({
    required int number,
    required String title,
    required String subtitle,
    required bool done,
    bool current = false,
    double? progress,
    VoidCallback? onTap,
    bool last = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = done ? Colors.green : (current ? const Color(0xff1EA7D7) : colors.outline);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: color.withValues(alpha: 0.15),
              child: done
                  ? Icon(Icons.check, color: color, size: 20)
                  : Text("$number", style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: TextStyle(fontSize: 13, color: colors.onSurface.withValues(alpha: 0.65))),
                  if (progress != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: progress.clamp(0, 1), minHeight: 6),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  static String? _date(dynamic raw) {
    final d = DateTime.tryParse(raw?.toString() ?? "");
    if (d == null) return null;
    const m = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    return "${d.day} ${m[d.month - 1]} ${d.year}";
  }
}
