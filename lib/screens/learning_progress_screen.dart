
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LearningProgressScreen extends StatefulWidget {
  const LearningProgressScreen({super.key});

  @override
  State<LearningProgressScreen> createState() =>
      _LearningProgressScreenState();
}

class _LearningProgressScreenState
    extends State<LearningProgressScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> learningActivities = [];
  List<Map<String, dynamic>> skills = [];

  bool isLoading = true;

  static const Color primaryPurple = Color(0xFF7B3FE4);
  static const Color lightPurple = Color(0xFFF3EDFF);

  @override
  void initState() {
    super.initState();
    loadLearningActivities();
  }

  // Load learning activities
  Future<void> loadLearningActivities() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('No user is currently logged in.');
      }

      final response = await supabase
          .from('learning_progress')
          .select('*, skills(skill_name)')
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        learningActivities =
            List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Error loading learning activities: $e');
    }
  }

  // Load user's skills for the dropdown
  Future<void> loadSkills() async {
    final user = supabase.auth.currentUser;

    if (user == null) return;

    final response = await supabase
        .from('skills')
        .select('id, skill_name')
        .eq('user_id', user.id)
        .order('skill_name');

    skills = List<Map<String, dynamic>>.from(response);
  }

  // Show messages
  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Format date
  String formatDate(String? date) {
    if (date == null || date.isEmpty) {
      return 'Not set';
    }

    try {
      final parsed = DateTime.parse(date);
      return '${parsed.month}/${parsed.day}/${parsed.year}';
    } catch (e) {
      return date;
    }
  }

  // Pick a date
  Future<DateTime?> pickDate(DateTime? currentDate) async {
    return await showDatePicker(
      context: context,
      initialDate: currentDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
  }

  // Add or edit learning activity
  Future<void> showActivityForm({
    Map<String, dynamic>? activity,
  }) async {
    await loadSkills();

    if (!mounted) return;

    if (skills.isEmpty) {
      showMessage('Please add a skill first.');
      return;
    }

    final titleController = TextEditingController(
      text: activity?['learning_title'] ?? '',
    );

    final descriptionController = TextEditingController(
      text: activity?['description'] ?? '',
    );

    String? selectedSkillId = activity?['skill_id']?.toString();

    if (selectedSkillId == null ||
        !skills.any((skill) => skill['id'].toString() == selectedSkillId)) {
      selectedSkillId = skills.first['id'].toString();
    }

    String selectedStatus = activity?['status'] ?? 'Not Started';

    int progress = activity?['progress_percentage'] ?? 0;

    DateTime? startDate = activity?['start_date'] != null
        ? DateTime.tryParse(activity!['start_date'])
        : null;

    DateTime? targetDate = activity?['target_date'] != null
        ? DateTime.tryParse(activity!['target_date'])
        : null;

    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              title: Text(
                activity == null
                    ? 'Add Learning Activity'
                    : 'Edit Learning Activity',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Activity Title',
                        hintText: 'e.g. Flutter Course',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 15),

                    DropdownButtonFormField<String>(
                      value: selectedSkillId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Related Skill',
                        border: OutlineInputBorder(),
                      ),
                      items: skills.map((skill) {
                        return DropdownMenuItem<String>(
                          value: skill['id'].toString(),
                          child: Text(skill['skill_name']),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          selectedSkillId = value;
                        });
                      },
                    ),

                    const SizedBox(height: 15),

                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Describe what you are learning',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'Progress',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    Slider(
                      value: progress.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 100,
                      activeColor: primaryPurple,
                      label: '$progress%',
                      onChanged: (value) {
                        setDialogState(() {
                          progress = value.round();

                          if (progress == 100) {
                            selectedStatus = 'Completed';
                          } else if (selectedStatus == 'Completed') {
                            selectedStatus = 'In Progress';
                          } else if (progress == 0) {
                            selectedStatus = 'Not Started';
                          } else {
                            selectedStatus = 'In Progress';
                          }
                        });
                      },
                    ),

                    Center(
                      child: Text(
                        '$progress%',
                        style: const TextStyle(
                          color: primaryPurple,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Not Started',
                          child: Text('Not Started'),
                        ),
                        DropdownMenuItem(
                          value: 'In Progress',
                          child: Text('In Progress'),
                        ),
                        DropdownMenuItem(
                          value: 'Completed',
                          child: Text('Completed'),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() {
                          selectedStatus = value!;

                          if (selectedStatus == 'Completed') {
                            progress = 100;
                          } else if (selectedStatus == 'Not Started') {
                            progress = 0;
                          } else if (progress == 0 ||
                              progress == 100) {
                            progress = 1;
                          }
                        });
                      },
                    ),

                    const SizedBox(height: 20),

                    // Start date
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        startDate == null
                            ? 'Set Start Date'
                            : 'Start: ${formatDate(startDate!.toIso8601String())}',
                      ),
                      onPressed: () async {
                        final date = await pickDate(startDate);

                        if (date != null) {
                          setDialogState(() {
                            startDate = date;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 8),

                    // Target date
                    OutlinedButton.icon(
                      icon: const Icon(Icons.event),
                      label: Text(
                        targetDate == null
                            ? 'Set Target Date'
                            : 'Target: ${formatDate(targetDate!.toIso8601String())}',
                      ),
                      onPressed: () async {
                        final date = await pickDate(targetDate);

                        if (date != null) {
                          setDialogState(() {
                            targetDate = date;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),

              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                        },
                  child: const Text('Cancel'),
                ),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryPurple,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (titleController.text.trim().isEmpty) {
                            showMessage('Please enter an activity title.');
                            return;
                          }

                          if (selectedSkillId == null) {
                            showMessage('Please select a skill.');
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                          });

                          try {
                            final user = supabase.auth.currentUser;

                            if (user == null) {
                              throw Exception('User not logged in.');
                            }

                            final data = {
                              'user_id': user.id,
                              'skill_id': selectedSkillId,
                              'learning_title':
                                  titleController.text.trim(),
                              'description':
                                  descriptionController.text.trim(),
                              'progress_percentage': progress,
                              'status': selectedStatus,
                              'start_date': startDate
                                  ?.toIso8601String()
                                  .split('T')
                                  .first,
                              'target_date': targetDate
                                  ?.toIso8601String()
                                  .split('T')
                                  .first,
                              'completed_at': selectedStatus == 'Completed'
                                  ? DateTime.now().toIso8601String()
                                  : null,
                            };

                            if (activity == null) {
                              await supabase
                                  .from('learning_progress')
                                  .insert(data);
                            } else {
                              await supabase
                                  .from('learning_progress')
                                  .update(data)
                                  .eq('id', activity['id'])
                                  .eq('user_id', user.id);
                            }

                            if (!mounted) return;

                            Navigator.pop(dialogContext);

                            await loadLearningActivities();

                            if (!mounted) return;

                            showMessage(
                              activity == null
                                  ? 'Learning activity added!'
                                  : 'Learning activity updated!',
                            );
                          } catch (e) {
                            setDialogState(() {
                              isSaving = false;
                            });

                            showMessage('Error saving activity: $e');
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          activity == null ? 'Add' : 'Save',
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();
  }

  // Delete activity
  Future<void> deleteActivity(
      Map<String, dynamic> activity) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Activity'),
          content: const Text(
            'Are you sure you want to delete this learning activity?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      final user = supabase.auth.currentUser;

      if (user == null) return;

      await supabase
          .from('learning_progress')
          .delete()
          .eq('id', activity['id'])
          .eq('user_id', user.id);

      await loadLearningActivities();

      if (!mounted) return;

      showMessage('Learning activity deleted.');
    } catch (e) {
      showMessage('Error deleting activity: $e');
    }
  }

  // Activity card
  Widget buildActivityCard(Map<String, dynamic> activity) {
    final skill = activity['skills'];

    final skillName = skill is Map
        ? skill['skill_name'] ?? 'Unknown Skill'
        : 'Unknown Skill';

    final progress =
        (activity['progress_percentage'] ?? 0) as int;

    final status = activity['status'] ?? 'Not Started';

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    activity['learning_title'] ??
                        'Untitled Activity',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: lightPurple,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: const TextStyle(
                      color: primaryPurple,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  color: primaryPurple,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  skillName.toString(),
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                  ),
                ),
              ],
            ),

            if (activity['description'] != null &&
                activity['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                activity['description'],
                style: const TextStyle(fontSize: 13),
              ),
            ],

            const SizedBox(height: 18),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Learning Progress',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '$progress%',
                  style: const TextStyle(
                    color: primaryPurple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            LinearProgressIndicator(
              value: progress.clamp(0, 100) / 100,
              minHeight: 9,
              backgroundColor: lightPurple,
              valueColor: const AlwaysStoppedAnimation<Color>(
                primaryPurple,
              ),
              borderRadius: BorderRadius.circular(10),
            ),

            const SizedBox(height: 15),

            Text(
              'Start Date: ${formatDate(activity['start_date'])}',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              'Target Date: ${formatDate(activity['target_date'])}',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Edit',
                  onPressed: () {
                    showActivityForm(activity: activity);
                  },
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: primaryPurple,
                  ),
                ),

                IconButton(
                  tooltip: 'Delete',
                  onPressed: () {
                    deleteActivity(activity);
                  },
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FF),

      appBar: AppBar(
        title: const Text(
          'Learning Progress',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: primaryPurple,
        elevation: 0,
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showActivityForm();
        },
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Activity'),
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: primaryPurple,
              ),
            )
          : RefreshIndicator(
              onRefresh: loadLearningActivities,
              child: learningActivities.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.only(bottom: 100),
                      children: const [
                        SizedBox(height: 120),
                        Icon(
                          Icons.trending_up,
                          size: 75,
                          color: Color(0xFFBBA5E8),
                        ),
                        SizedBox(height: 15),
                        Center(
                          child: Text(
                            'No learning activities yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Start tracking your learning progress.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        100,
                      ),
                      itemCount: learningActivities.length,
                      itemBuilder: (context, index) {
                        return buildActivityCard(
                          learningActivities[index],
                        );
                      },
                    ),
            ),
    );
  }
}
