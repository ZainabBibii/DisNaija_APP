// ignore_for_file: empty_catches

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/local_storage_service.dart';

import '../../../core/widgets/offline_banner.dart';

import 'upload_images_screen.dart';
import '../../../core/utils/user_message.dart';

class ClassificationScreen extends StatefulWidget {
  final int serviceId;
  final int categoryId;
  final int? offlineServiceId;

  const ClassificationScreen({
    super.key,
    required this.serviceId,
    required this.categoryId,
    this.offlineServiceId,
  });

  @override
  State<ClassificationScreen> createState() => _ClassificationScreenState();
}

class _ClassificationScreenState extends State<ClassificationScreen> {
  /// IDs may be stored as numbers or text (server JSON, offline cache).
  static int _asId(dynamic v) =>
      v is int ? v : int.tryParse(v?.toString() ?? "") ?? -1;

  /// =====================================================
  /// DATA
  /// =====================================================

  List<dynamic> sections = [];

  final List<Map<String, dynamic>> allQuestions = [];

  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool loading = true;

  bool isSubmitting = false;

  bool isOffline = !ConnectivityService.isOnline;

  int currentQuestionIndex = 0;

  int? activeIntroSectionIndex;

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  StreamSubscription<bool>? _connectivitySubscription;

  /// =====================================================
  /// SECTION IMAGES
  /// =====================================================

  final List<String> sectionImages = [
    "assets/images/section1.png",
    "assets/images/section2.png",
    "assets/images/section3.png",
    "assets/images/section4.png",
    "assets/images/section5.png",
  ];

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    _listenConnectivity();

    loadQuestions();
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  @override
  void dispose() {
    _connectivitySubscription?.cancel();

    super.dispose();
  }

  /// =====================================================
  /// CONNECTIVITY LISTENER
  /// =====================================================

  void _listenConnectivity() {
    _connectivitySubscription?.cancel();

    _connectivitySubscription = ConnectivityService.connectionStream.listen(
      (connected) {
        if (!mounted) return;

        setState(() {
          isOffline = !connected;
        });
      },
    );
  }

  /// =====================================================
  /// LOAD QUESTIONS
  /// =====================================================

  Future<void> loadQuestions() async {
    try {
      Map<String, dynamic>? data;

      /// =============================================
      /// TRY SERVICE QUESTIONNAIRE
      /// =============================================

      try {
        data = await ApiService.getQuestionnaire(
          widget.serviceId,
        );
      } catch (_) {}

      /// =============================================
      /// FALLBACK TEMPLATE
      /// =============================================

      data ??= await ApiService.fetchQuestionnaireTemplate(
        widget.categoryId,
      );

      sections = data["sections"] ?? [];

      allQuestions.clear();

      for (int sectionIndex = 0;
          sectionIndex < sections.length;
          sectionIndex++) {
        final section = sections[sectionIndex];

        final questions = section["questions"] ?? [];

        for (final question in questions) {
          allQuestions.add({
            "section_index": sectionIndex,
            "section_title": section["title"],
            ...Map<String, dynamic>.from(question),
          });
        }
      }

      /// =============================================
      /// LOAD SAVED DRAFT
      /// =============================================

      final draft = await ApiService.getDraftLocally();

      if (draft != null) {
        final savedServiceId = draft["questionnaire_service_id"];

        if (savedServiceId == widget.serviceId) {
          currentQuestionIndex = draft["questionnaire_current_index"] ?? 0;

          activeIntroSectionIndex = draft["questionnaire_active_section"];

          final answers = draft["answers"] ?? [];

          for (final answer in answers) {
            final question = allQuestions.firstWhere(
              (q) => q["id"].toString() == answer["question_id"].toString(),
              orElse: () => {},
            );

            final rawSaved = answer["saved_answer"];

            if (rawSaved is Map) {
              question["saved_answer"] = Map<String, dynamic>.from(rawSaved);
            }
          }
        }
      }

      /// =============================================
      /// ANSWERS SAVED ON THE PHONE BUT NOT YET SYNCED
      /// (newer than what the server returned)
      /// =============================================

      final ids = {
        widget.serviceId.toString(),
        (widget.offlineServiceId ?? widget.serviceId).toString(),
      };
      for (final raw in LocalStorageService.getOfflineAnswers()) {
        if (raw is! Map || !ids.contains(raw["service_id"]?.toString())) {
          continue;
        }
        final answer = Map<String, dynamic>.from(raw);
        for (final q in allQuestions) {
          if (q["id"].toString() != answer["question_id"].toString()) continue;
          final saved = <String, dynamic>{};
          for (final k in const [
            "selected_option_id",
            "selected_option_ids",
            "answer_text",
          ]) {
            if (answer.containsKey(k)) saved[k] = answer[k];
          }
          if (saved.isNotEmpty) q["saved_answer"] = saved;
        }
      }

      /// =============================================
      /// FIRST TIME SECTION
      /// =============================================

      if (activeIntroSectionIndex == null &&
          currentQuestionIndex == 0 &&
          sections.isNotEmpty) {
        activeIntroSectionIndex = 0;
      }

      if (!mounted) return;

      setState(() {
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });

      _showError(userMessage(e));
    }
  }

  /// =====================================================
  /// PROGRESS
  /// =====================================================

  double get progress {
    if (allQuestions.isEmpty) {
      return 0;
    }

    return (currentQuestionIndex + 1) / allQuestions.length;
  }

  String get stepText {
    return "Step ${currentQuestionIndex + 1}/${allQuestions.length}";
  }

  /// =====================================================
  /// CHECK ANSWER
  /// =====================================================

  bool isAnswered(
    Map<String, dynamic> question,
  ) {
    final dynamic rawSaved = question["saved_answer"];

    Map<String, dynamic>? saved;

    if (rawSaved is Map) {
      saved = Map<String, dynamic>.from(rawSaved);
    }

    final type = question["question_type"] ?? "";

    if (type == "facility" || type == "multi_choice") {
      return saved?["selected_option_ids"]?.isNotEmpty == true;
    }

    if (type == "text") {
      return (saved?["answer_text"] ?? "").toString().trim().isNotEmpty;
    }

    if (type == "dropdown") {
      return saved?["selected_option_id"] != null;
    }

    return saved?["selected_option_id"] != null;
  }

  /// =====================================================
  /// SAVE QUESTIONNAIRE DRAFT
  /// =====================================================

  Future<void> saveQuestionnaireDraft() async {
    try {
      await ApiService.saveDraftLocally({
        "questionnaire_service_id": widget.serviceId,
        "questionnaire_current_index": currentQuestionIndex,
        "questionnaire_active_section": activeIntroSectionIndex,
        "answers": allQuestions
            .where(
              (q) => q["saved_answer"] != null,
            )
            .map(
              (q) => {
                "question_id": q["id"],
                "saved_answer": q["saved_answer"],
              },
            )
            .toList(),
      });
    } catch (e) {}
  }

  /// =====================================================
  /// SAVE SINGLE ANSWER
  /// =====================================================

  Future<void> saveAnswer({
    required int questionId,
    required int optionId,
    required int score,
  }) async {
    await ApiService.saveAnswer(
      {
        "service_id": widget.offlineServiceId ?? widget.serviceId,
        "question_id": questionId,
        "selected_option_id": optionId,
        "score": score,
      },
    );
  }

  /// =====================================================
  /// NEXT QUESTION
  /// =====================================================

  void nextQuestion() {
    final currentSection = allQuestions[currentQuestionIndex]["section_index"];

    if (currentQuestionIndex < allQuestions.length - 1) {
      final nextIndex = currentQuestionIndex + 1;

      final nextSection = allQuestions[nextIndex]["section_index"];

      if (nextSection != currentSection) {
        showSectionCompletedDialog(
          nextSection,
        );
      } else {
        setState(() {
          currentQuestionIndex++;
        });
        saveQuestionnaireDraft();
      }
    } else {
      showFinalConfirmation();
    }
  }

  /// =====================================================
  /// FINAL SUBMIT
  /// =====================================================

  Future<void> showFinalConfirmation() async {
    if (isSubmitting) return;

    setState(() {
      isSubmitting = true;
    });

    try {
      final result = await ApiService.submitQuestionnaire(
        widget.serviceId,
      );

      if (!mounted) return;

      if (result["status"] == true) {
        // Rating worked out on the phone, so billing can be shown offline.
        final localRating = ApiService.calculateLocalRating(
          allQuestions,
        );
        final serverRating = double.tryParse(result["rating"]?.toString() ?? "");
        final rating = serverRating ?? localRating;
        if (rating != null) {
          await ApiService.saveLocalRating(widget.serviceId, rating);
          if (widget.offlineServiceId != null) {
            await ApiService.saveLocalRating(widget.offlineServiceId, rating);
          }
        }

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => UploadImagesScreen(
              serviceId: widget.serviceId,
              offlineServiceId: widget.offlineServiceId ?? widget.serviceId,
            ),
          ),
        );
      } else {
        _showError(
          result["message"] ?? "Failed to submit questionnaire",
        );
      }
    } catch (e) {
      if (!mounted) return;

      _showError(userMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  /// =====================================================
  /// ERROR MESSAGE
  /// =====================================================

  void _showError(
    String message,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          message,
        ),
      ),
    );
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    /// LOADING

    if (loading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Column(
          children: [
            OfflineBanner(
              isOffline: isOffline,
            ),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),
          ],
        ),
      );
    }

    /// EMPTY

    if (allQuestions.isEmpty) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Column(
          children: [
            OfflineBanner(
              isOffline: isOffline,
            ),
            const Expanded(
              child: Center(
                child: Text(
                  "No questions are available for this category yet.",
                ),
              ),
            ),
          ],
        ),
      );
    }

    /// INTRO SCREEN

    if (activeIntroSectionIndex != null) {
      return buildSectionIntro(
        activeIntroSectionIndex!,
      );
    }

    final question = allQuestions[currentQuestionIndex];

    final type = question["question_type"] ?? "single_choice";

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            /// =================================================
            /// OFFLINE BANNER
            /// =================================================

            OfflineBanner(
              isOffline: isOffline,
            ),

            /// =================================================
            /// HEADER
            /// =================================================

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 14,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (currentQuestionIndex == 0) {
                        Navigator.pop(
                          context,
                        );
                      } else {
                        setState(() {
                          currentQuestionIndex--;
                        });
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xff1EA7D7,
                        ),
                        borderRadius: BorderRadius.circular(
                          14,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new,
                        color: colors.surface,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 16,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stepText,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(
                          height: 8,
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            20,
                          ),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 8,
                            backgroundColor: colors.surfaceContainerHighest,
                            color: const Color(
                              0xff1EA7D7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            /// =================================================
            /// BODY
            /// =================================================

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              height: 10,
                            ),

                            /// SECTION CHIP

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xff1EA7D7,
                                ).withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(
                                  30,
                                ),
                              ),
                              child: Text(
                                question["section_title"]?.toString() ?? "",
                                style: const TextStyle(
                                  color: Color(
                                    0xff1EA7D7,
                                  ),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),

                            const SizedBox(
                              height: 24,
                            ),

                            /// QUESTION

                            Text(
                              question["question_text"]?.toString() ?? "",
                              style: const TextStyle(
                                fontSize: 26,
                                height: 1.3,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(
                              height: 18,
                            ),

                            /// INFO BOX

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(
                                16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(
                                  18,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.info_outline,
                                    color: Colors.blue,
                                    size: 20,
                                  ),
                                  const SizedBox(
                                    width: 12,
                                  ),
                                  Expanded(
                                    child: Text(
                                      "Your selected option contributes to the final service rating and classification result.",
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: colors.onSurface.withValues(
                                          alpha: 0.7,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(
                              height: 24,
                            ),

                            /// TYPE

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  (type == "facility" || type == "multi_choice")
                                      ? "Multiple Selection"
                                      : "Single Selection",
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: colors.onSurface.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                                Text(
                                  "${(progress * 100).toInt()}%",
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Color(
                                      0xff1EA7D7,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(
                              height: 28,
                            ),

                            /// OPTIONS

                            buildOptions(
                              question,
                            ),

                            const SizedBox(
                              height: 40,
                            ),
                          ],
                        ),
                      ),
                    ),

                    /// =================================================
                    /// BUTTONS
                    /// =================================================

                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 58,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: isAnswered(
                                question,
                              )
                                  ? const Color(
                                      0xff1EA7D7,
                                    )
                                  : Colors.grey,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  18,
                                ),
                              ),
                            ),
                            onPressed: isAnswered(
                              question,
                            )
                                ? nextQuestion
                                : null,
                            child: const Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(
                          height: 12,
                        ),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  18,
                                ),
                              ),
                            ),
                            onPressed: nextQuestion,
                            child: const Text(
                              "Skip For Now",
                            ),
                          ),
                        ),
                        const SizedBox(
                          height: 22,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// BUILD OPTIONS
  /// =====================================================

  Widget buildOptions(
    Map<String, dynamic> question,
  ) {
    final type = question["question_type"] ?? "";

    Map<String, dynamic>? saved;

    final dynamic rawSaved = question["saved_answer"];

    if (rawSaved is Map) {
      saved = Map<String, dynamic>.from(rawSaved);
    }

    /// MULTIPLE CHOICE

    if (type == "facility" || type == "multi_choice") {
      final List<int> selectedIds = ((saved?["selected_option_ids"] as List?) ?? [])
          .map(_asId)
          .toList();

      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: question["options"].map<Widget>(
          (option) {
            final bool isSelected = selectedIds.contains(
              _asId(option["id"]),
            );

            return GestureDetector(
              onTap: () async {
                List updated = List.from(
                  selectedIds,
                );

                if (isSelected) {
                  updated.remove(
                    _asId(option["id"]),
                  );
                } else {
                  updated.add(
                    _asId(option["id"]),
                  );
                }

                // Show the tick straight away and keep it on the phone first,
                // so nothing is lost if the network is slow or drops.
                final saved = {"selected_option_ids": updated};
                setState(() {
                  question["saved_answer"] = saved;
                });
                await saveQuestionnaireDraft();

                try {
                  await ApiService.saveAnswer({
                    "service_id": widget.offlineServiceId ?? widget.serviceId,
                    "question_id": question["id"],
                    "selected_option_ids": updated,
                    "score": ApiService.scoreForAnswer(
                      Map<String, dynamic>.from(question),
                      saved,
                    ),
                  });
                } catch (e) {
                  if (mounted) _showError(userMessage(e));
                }
              },
              child: optionUI(
                text: option["option_text"].toString(),
                selected: isSelected,
              ),
            );
          },
        ).toList(),
      );
    }

    /// TEXT FIELD

if (type == "text") {
  return TextFormField(
    initialValue: saved?["answer_text"]?.toString() ?? "",
    maxLines: 4,
    decoration: InputDecoration(
      hintText: "Enter your answer",
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    onChanged: (value) async {
      question["saved_answer"] = {
        "answer_text": value,
      };

      await ApiService.saveAnswer({
        "service_id":
            widget.offlineServiceId ?? widget.serviceId,
        "question_id": question["id"],
        "answer_text": value,
      });

      await saveQuestionnaireDraft();

      if (mounted) {
        setState(() {});
      }
    },
  );
}

/// DROPDOWN

if (type == "dropdown") {
  final options =
      List<Map<String, dynamic>>.from(question["options"] ?? []);

  return DropdownButtonFormField<int>(
    initialValue: saved?["selected_option_id"],
    decoration: InputDecoration(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    hint: const Text(
      "Select an option",
    ),
    items: options.map((option) {
      return DropdownMenuItem<int>(
        value: _asId(option["id"]),
        child: Text(
          option["option_text"].toString(),
        ),
      );
    }).toList(),
    onChanged: (value) async {
      if (value == null) return;

      final selectedOption = options.firstWhere(
        (o) => o["id"] == value,
      );

      await saveAnswer(
        questionId: _asId(question["id"]),
        optionId: value,
        score: (selectedOption["score"] ?? 0) as int,
      );

      if (!mounted) return;

      setState(() {
        question["saved_answer"] = {
          "selected_option_id": value,
        };
      });

      await saveQuestionnaireDraft();
    },
  );
}

    /// SINGLE CHOICE

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: question["options"].map<Widget>(
        (option) {
          final bool selected = saved?["selected_option_id"].toString() ==
              option["id"].toString();

          return GestureDetector(
            onTap: () async {
              await saveAnswer(
                questionId: _asId(question["id"]),
                optionId: _asId(option["id"]),
                score: (option["score"] ?? 0) as int,
              );

              if (!mounted) return;

              setState(() {
                question["saved_answer"] = {
                  "selected_option_id": option["id"],
                };
              });

              await saveQuestionnaireDraft();
            },
            child: optionUI(
              text: option["option_text"].toString(),
              selected: selected,
            ),
          );
        },
      ).toList(),
    );
  }

  /// =====================================================
  /// OPTION UI
  /// =====================================================

  Widget optionUI({
    required String text,
    required bool selected,
  }) {
    final colors = Theme.of(context).colorScheme;

    return AnimatedContainer(
      duration: const Duration(
        milliseconds: 220,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: selected
            ? const Color(
                0xff1EA7D7,
              )
            : colors.surface,
        borderRadius: BorderRadius.circular(
          18,
        ),
        border: Border.all(
          width: 1.4,
          color: selected
              ? const Color(
                  0xff1EA7D7,
                )
              : colors.outline.withValues(
                  alpha: 0.2,
                ),
        ),
        boxShadow: [
          if (selected)
            BoxShadow(
              color: const Color(
                0xff1EA7D7,
              ).withValues(
                alpha: 0.22,
              ),
              blurRadius: 12,
              offset: const Offset(
                0,
                4,
              ),
            ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(
              milliseconds: 220,
            ),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? Colors.white : Colors.transparent,
              border: Border.all(
                color: selected ? Colors.white : colors.outline,
              ),
            ),
            child: selected
                ? const Icon(
                    Icons.check,
                    size: 14,
                    color: Color(
                      0xff1EA7D7,
                    ),
                  )
                : null,
          ),
          const SizedBox(
            width: 12,
          ),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// SECTION INTRO
  /// =====================================================

  Widget buildSectionIntro(
    int sectionIndex,
  ) {
    final section = sections[sectionIndex];

    final String title = section["title"]?.toString() ?? "";

    final String description = section["description"]?.toString() ?? "";

    final image = sectionImages[sectionIndex % sectionImages.length];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            OfflineBanner(
              isOffline: isOffline,
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                  ),
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 20,
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          onTap: () {
                            if (sectionIndex > 0) {
                              setState(
                                () {
                                  activeIntroSectionIndex = sectionIndex - 1;
                                },
                              );
                            } else {
                              Navigator.pop(
                                context,
                              );
                            }
                          },
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xff1EA7D7,
                              ),
                              borderRadius: BorderRadius.circular(
                                14,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 45,
                      ),
                      Image.asset(
                        image,
                        height: 220,
                      ),
                      const SizedBox(
                        height: 45,
                      ),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(
                        height: 18,
                      ),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(
                                alpha: 0.65,
                              ),
                        ),
                      ),
                      const SizedBox(
                        height: 18,
                      ),
                      Text(
                        "Provide accurate and complete information to improve the quality and credibility of your service profile.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(
                                alpha: 0.5,
                              ),
                        ),
                      ),
                      const SizedBox(
                        height: 45,
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(
                              0xff1EA7D7,
                            ),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                18,
                              ),
                            ),
                          ),
                          onPressed: () {
                            setState(
                              () {
                                activeIntroSectionIndex = null;
                              },
                            );
                          },
                          child: const Text(
                            "Proceed",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 14,
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                18,
                              ),
                            ),
                          ),
                          onPressed: () {
                            setState(
                              () {
                                activeIntroSectionIndex = null;
                              },
                            );
                          },
                          child: const Text(
                            "Not Now",
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 30,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// SECTION COMPLETE DIALOG
  /// =====================================================

  void showSectionCompletedDialog(
    int nextSectionIndex,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              28,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(
              28,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blue.withValues(
                      alpha: 0.12,
                    ),
                  ),
                  child: const Icon(
                    Icons.check,
                    color: Color(
                      0xff1EA7D7,
                    ),
                    size: 42,
                  ),
                ),
                const SizedBox(
                  height: 26,
                ),
                const Text(
                  "Section Completed",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(
                  height: 16,
                ),
                Text(
                  "You have successfully completed this questionnaire section.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: Theme.of(context).colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                  ),
                ),
                const SizedBox(
                  height: 28,
                ),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(
                        0xff1EA7D7,
                      ),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          18,
                        ),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );

                      setState(() {
                        currentQuestionIndex++;

                        activeIntroSectionIndex = nextSectionIndex;
                      });

                      saveQuestionnaireDraft();
                    },
                    child: const Text(
                      "Continue",
                    ),
                  ),
                ),
                const SizedBox(
                  height: 12,
                ),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          18,
                        ),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );

                      Navigator.pop(
                        context,
                      );
                    },
                    child: const Text(
                      "Return To Menu",
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
