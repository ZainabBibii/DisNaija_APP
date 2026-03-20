import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import 'congratulations_screen.dart';

class ClassificationScreen extends StatefulWidget {
  final int serviceId;

  const ClassificationScreen({super.key, required this.serviceId});

  @override
  State<ClassificationScreen> createState() => _ClassificationScreenState();
}

class _ClassificationScreenState extends State<ClassificationScreen> {
  List<dynamic> sections = [];
  List<Map<String, dynamic>> allQuestions = [];
  String get stepText {
    return "Step ${currentQuestionIndex + 1}/${allQuestions.length}";
  }

  bool loading = true;
  bool isSubmitting = false;
  int? _activeIntroSectionIndex;
  final List<String> sectionImages = [
    "assets/images/section1.png",
    "assets/images/section2.png",
    "assets/images/section3.png",
    "assets/images/section4.png",
    "assets/images/section5.png",
  ];

  int currentQuestionIndex = 0;
  int? lastSectionIndex;
  bool _isAnswered(Map<String, dynamic> q) {
    final saved = q["saved_answer"] as Map<String, dynamic>?;
    final type = q["question_type"];

    if (type == "facility") {
      return saved?["selected_option_ids"]?.isNotEmpty == true;
    }

    return saved?["selected_option_id"] != null;
  }

  @override
  void initState() {
    super.initState();
    loadQuestions();
  }

  Future<void> loadQuestions() async {
    final data = await ApiService.getQuestionnaire(widget.serviceId);

    sections = data["sections"];

    for (int s = 0; s < sections.length; s++) {
      for (var q in sections[s]["questions"]) {
        allQuestions.add({
          "section_index": s,
          "section_title": sections[s]["title"],
          ...q,
        });
      }
    }

    // 🔥 Show intro of first section initially
    _activeIntroSectionIndex = 0;

    setState(() {
      loading = false;
    });
  }

  Future<void> saveAnswer(
    int questionId,
    int? optionId,
    int score,
  ) async {
    await ApiService.saveAnswer({
      "service_id": widget.serviceId,
      "question_id": questionId,
      "selected_option_id": optionId,
      "score": score,
    });
  }

  double get progress {
    if (allQuestions.isEmpty) return 0;
    return (currentQuestionIndex + 1) / allQuestions.length;
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_activeIntroSectionIndex != null) {
      return _buildSectionIntro(_activeIntroSectionIndex!);
    }

    final q = allQuestions[currentQuestionIndex];
    String type = q["question_type"] ?? "single_choice";

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            /// 🔹 BACK + PROGRESS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (currentQuestionIndex == 0) {
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          "/agentHome",
                          (route) => false,
                        );
                      } else {
                        setState(() {
                          currentQuestionIndex--;
                        });
                      }
                    },
                    child: CircleAvatar(
                      backgroundColor: Colors.blue,
                      child: Icon(Icons.arrow_back,
                          color: Theme.of(context).colorScheme.surface),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: 0.3),
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 25),
                child: Column(
                  children: [
                    /// 🔥 SCROLLABLE CONTENT
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),

                            /// QUESTION TITLE
                            Text(
                              q["question_text"]?.toString() ?? "",
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 15),

                            /// REMINDER
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: "Reminder: ",
                                    style: TextStyle(
                                      color: Colors.blue,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        "Your selected option will contribute to the overall rating of this hotel.",
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: 0.54),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),
                            const Divider(),
                            const SizedBox(height: 10),

                            /// STEP ROW
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  type == "facility"
                                      ? "Select multiple options"
                                      : type == "yes_no"
                                          ? "Select Yes or No"
                                          : "Select one option",
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.54),
                                  ),
                                ),
                                Text(
                                  stepText,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.54),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 25),

                            /// OPTIONS
                            _buildOptions(q),

                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),

                    /// 🔥 FIXED BUTTONS (NOT SCROLLING)
                    Column(
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _isAnswered(q) ? Colors.blue : Colors.grey,
                            foregroundColor:
                                Theme.of(context).colorScheme.surface,
                            minimumSize: const Size(double.infinity, 55),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          onPressed: _isAnswered(q) ? _nextQuestion : null,
                          child: const Text(
                            "Save & Continue",
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 55),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          onPressed: _nextQuestion,
                          child: const Text("Skip For Now"),
                        ),
                        const SizedBox(height: 25),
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

  Widget _buildSectionIntro(int sectionIndex) {
    final section = sections[sectionIndex];

    final String title = section["description"]?.toString().trim() ?? "";

    final words = title.isNotEmpty ? title.split(" ") : [];

    final image = sectionImages[sectionIndex % sectionImages.length];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            children: [
              const SizedBox(height: 20),

              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () {
                    if (sectionIndex > 0) {
                      setState(() {
                        _activeIntroSectionIndex = sectionIndex - 1;
                      });
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: CircleAvatar(
                    backgroundColor: Colors.blue,
                    child: Icon(Icons.arrow_back,
                        color: Theme.of(context).colorScheme.surface),
                  ),
                ),
              ),

              const Spacer(),

              /// IMAGE
              Image.asset(
                image,
                height: 180,
              ),

              const SizedBox(height: 40),

              /// TITLE WITH BLUE ACCENT
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: words.isNotEmpty ? words.first : "",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const TextSpan(text: " "),
                    TextSpan(
                      text: words.length > 1 ? words.skip(1).join(" ") : "",
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              Text(
                "Provide complete information about this hotel to successfully update your data records.",
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.54)),
              ),

              const Spacer(),

              /// PROCEED
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Theme.of(context).colorScheme.surface,
                  minimumSize: const Size(double.infinity, 55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () {
                  setState(() {
                    _activeIntroSectionIndex = null;
                  });
                },
                child: const Text("Proceed"),
              ),

              const SizedBox(height: 15),

              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 55),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () {
                  setState(() {
                    _activeIntroSectionIndex = null;
                  });
                },
                child: const Text("Not now"),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  void _nextQuestion() {
    int currentSection = allQuestions[currentQuestionIndex]["section_index"];

    if (currentQuestionIndex < allQuestions.length - 1) {
      int nextQuestionIndex = currentQuestionIndex + 1;

      int nextSection = allQuestions[nextQuestionIndex]["section_index"];

      // 🔥 If section changed → show completion popup
      if (nextSection != currentSection) {
        _showSectionCompletedDialog(nextSection);
      } else {
        setState(() {
          currentQuestionIndex++;
        });
      }
    } else {
      _showFinalConfirmation();
    }
  }

  void _showSectionCompletedDialog(int nextSectionIndex) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(25),
        ),
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 35,
                backgroundColor: Color(0xffE3F2FD),
                child: Icon(
                  Icons.check,
                  color: Colors.blue,
                  size: 35,
                ),
              ),

              const SizedBox(height: 25),

              const Text(
                "Congratulations",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              Text(
                "You have successfully completed this section.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.54),
                ),
              ),

              const SizedBox(height: 25),

              /// Move Next
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);

                  setState(() {
                    currentQuestionIndex++;
                    _activeIntroSectionIndex = nextSectionIndex;
                  });
                },
                child: const Text("Move on to the next"),
              ),

              const SizedBox(height: 15),

              /// Return to menu
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: const Text("Return back to menu"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFinalConfirmation() async {
    if (isSubmitting) return;

    setState(() => isSubmitting = true);

    try {
      final result = await ApiService.submitQuestionnaire(widget.serviceId);

      if (result["status"] == true) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => CongratulationsScreen(serviceId: widget.serviceId),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      setState(() => isSubmitting = false);
    }
  }

  Widget _buildOptions(Map<String, dynamic> q) {
    String type = q["question_type"] ?? "single_choice";
    final saved = q["saved_answer"];

    /// ✅ MULTI SELECT (facility)
    if (type == "facility") {
      List selectedIds = saved?["selected_option_ids"] ?? [];

      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: q["options"].map<Widget>((opt) {
          final isSelected = selectedIds.contains(opt["id"] as int);

          return GestureDetector(
            onTap: () async {
              List newSelected = List.from(selectedIds);

              if (isSelected) {
                newSelected.remove(opt["id"] as int);
              } else {
                newSelected.add(opt["id"] as int);
              }

              await ApiService.saveAnswer({
                "service_id": widget.serviceId,
                "question_id": q["id"],
                "selected_option_ids": newSelected,
              });

              setState(() {
                q["saved_answer"] = {"selected_option_ids": newSelected};
              });
            },
            child: _optionUI(opt["option_text"].toString(), isSelected),
          );
        }).toList(),
      );
    }

    /// ✅ YES / NO
    if (type == "yes_no") {
      final options = [
        {"id": 1, "text": "Yes", "score": 5},
        {"id": 2, "text": "No", "score": 0},
      ];

      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: options.map<Widget>((opt) {
          final selected = saved?["selected_option_id"] == opt["id"];

          return GestureDetector(
            onTap: () async {
              await saveAnswer(
                q["id"] as int,
                opt["id"] as int,
                opt["score"] as int,
              );

              setState(() {
                q["saved_answer"] = {"selected_option_id": opt["id"]};
              });
            },
            child: _optionUI(opt["text"].toString(), selected),
          );
        }).toList(),
      );
    }

    /// ✅ SINGLE CHOICE
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: q["options"].map<Widget>((opt) {
        final selected =
            saved?["selected_option_id"].toString() == opt["id"].toString();

        return GestureDetector(
          onTap: () async {
            await saveAnswer(
              q["id"] as int,
              opt["id"] as int,
              (opt["score"] ?? 0) as int,
            );

            setState(() {
              q["saved_answer"] = {"selected_option_id": opt["id"]};
            });
          },
          child: _optionUI(opt["option_text"].toString(), selected),
        );
      }).toList(),
    );
  }

  Widget _optionUI(String text, bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? Colors.blue : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: selected
              ? Colors.blue
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.26),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: selected
              ? Theme.of(context).colorScheme.surface
              : Theme.of(context).colorScheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
