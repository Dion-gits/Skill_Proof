
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CareerGoalsScreen extends StatefulWidget {
  const CareerGoalsScreen({super.key});

  @override
  State<CareerGoalsScreen> createState() => _CareerGoalsScreenState();
}

class _CareerGoalsScreenState extends State<CareerGoalsScreen> {
  final supabase = Supabase.instance.client;

  List<Map<String, dynamic>> careerGoals = [];
  bool isLoading = true;

  static const Color primaryPurple = Color(0xFF7B3FE4);
  static const Color lightPurple = Color(0xFFF3EDFF);

  final List<String> statuses = [
    'Not Started',
    'In Progress',
    'Achieved',
    'On Hold',
  ];

  @override
  void initState() {
    super.initState();
    loadCareerGoals();
  }

  // LOAD CAREER GOALS
  Future<void> loadCareerGoals() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('No user is currently logged in.');
      }

      final response = await supabase
          .from('career_goals')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        careerGoals = List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Error loading career goals: $e');
    }
  }

  // DISPLAY MESSAGE
  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // FORMAT DATE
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

  // ADD OR EDIT CAREER GOAL
  Future<void> showGoalForm({Map<String, dynamic>? goal}) async {
    final isEditing = goal != null;

    final titleController = TextEditingController(
      text: goal?['title']?.toString() ?? '',
    );

    final roleController = TextEditingController(
      text: goal?['target_role']?.toString() ?? '',
    );

    final descriptionController = TextEditingController(
      text: goal?['description']?.toString() ?? '',
    );

    String selectedStatus = goal?['status']?.toString() ?? 'In Progress';

    DateTime? targetDate;

    if (goal?['target_date'] != null) {
      targetDate = DateTime.tryParse(goal!['target_date'].toString());
    }

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            return AlertDialog(
              title: Text(
                isEditing ? 'Edit Career Goal' : 'Add Career Goal',
                style: const TextStyle(
                  color: primaryPurple,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'Goal Title',
                          hintText: 'Example: Become a Programmer',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a goal title.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 15),

                      TextFormField(
                        controller: roleController,
                        decoration: const InputDecoration(
                          labelText: 'Target Role',
                          hintText: 'Example: Software Developer',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 15),

                      TextFormField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText: 'Describe your career goal...',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 15),

                      DropdownButtonFormField<String>(
                        value: selectedStatus,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          border: OutlineInputBorder(),
                        ),
                        items: statuses.map((status) {
                          return DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            dialogSetState(() {
                              selectedStatus = value;
                            });
                          }
                        },
                      ),

                      const SizedBox(height: 15),

                      OutlinedButton.icon(
                        onPressed: () async {
                          final pickedDate = await showDatePicker(
                            context: dialogContext,
                            initialDate: targetDate ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );

                          if (pickedDate != null) {
                            dialogSetState(() {
                              targetDate = pickedDate;
                            });
                          }
                        },
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          targetDate == null
                              ? 'Choose Target Date'
                              : formatDate(
                                  targetDate!.toIso8601String(),
                                ),
                        ),
                      ),

                      if (targetDate != null)
                        TextButton(
                          onPressed: () {
                            dialogSetState(() {
                              targetDate = null;
                            });
                          },
                          child: const Text('Remove Date'),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryPurple,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (!formKey.currentState!.validate()) {
                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'title': titleController.text.trim(),
                      'target_role': roleController.text.trim(),
                      'description': descriptionController.text.trim(),
                      'status': selectedStatus,

                      
                      'target_date': targetDate == null
                          ? null
                          : targetDate!.toIso8601String().split('T')[0],
                    });
                  },
                  child: Text(isEditing ? 'Update' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    roleController.dispose();
    descriptionController.dispose();

    if (result == null) return;

    await saveCareerGoal(result, goal: goal);
  }

  // SAVE CAREER GOAL
  Future<void> saveCareerGoal(
    Map<String, dynamic> data, {
    Map<String, dynamic>? goal,
  }) async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('No user is currently logged in.');
      }

      setState(() {
        isLoading = true;
      });

      if (goal == null) {
        await supabase.from('career_goals').insert({
          ...data,
          'user_id': user.id,
        });
      } else {
        await supabase
            .from('career_goals')
            .update(data)
            .eq('id', goal['id'])
            .eq('user_id', user.id);
      }

      if (!mounted) return;

      showMessage(
        goal == null
            ? 'Career goal added successfully!'
            : 'Career goal updated successfully!',
      );

      await loadCareerGoals();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Error saving career goal: $e');
    }
  }

  // DELETE CAREER GOAL
  Future<void> deleteCareerGoal(Map<String, dynamic> goal) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Career Goal'),
          content: const Text(
            'Are you sure you want to delete this career goal?',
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

      if (user == null) {
        throw Exception('No user is currently logged in.');
      }

      await supabase
          .from('career_goals')
          .delete()
          .eq('id', goal['id'])
          .eq('user_id', user.id);

      if (!mounted) return;

      showMessage('Career goal deleted successfully!');
      await loadCareerGoals();
    } catch (e) {
      if (!mounted) return;
      showMessage('Error deleting career goal: $e');
    }
  }

  // CAREER GOAL CARD
  Widget buildGoalCard(Map<String, dynamic> goal) {
    final status = goal['status']?.toString() ?? 'In Progress';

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
                const Icon(
                  Icons.flag_outlined,
                  color: primaryPurple,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    goal['title'] ?? 'Untitled Goal',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (goal['target_role'] != null &&
                goal['target_role'].toString().isNotEmpty)
              Text(
                'Target Role: ${goal['target_role']}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.grey,
                ),
              ),

            if (goal['description'] != null &&
                goal['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                goal['description'],
                style: const TextStyle(fontSize: 13),
              ),
            ],

            const SizedBox(height: 15),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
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
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Target Date: ${formatDate(goal['target_date']?.toString())}',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),

            const Divider(height: 25),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    showGoalForm(goal: goal);
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: primaryPurple,
                  ),
                ),

                TextButton.icon(
                  onPressed: () {
                    deleteCareerGoal(goal);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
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
          'Career Goals',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: primaryPurple,
        elevation: 0,
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: primaryPurple,
              ),
            )
          : RefreshIndicator(
              onRefresh: loadCareerGoals,
              child: careerGoals.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 120),
                        Icon(
                          Icons.flag_outlined,
                          size: 75,
                          color: Color(0xFFBBA5E8),
                        ),
                        SizedBox(height: 15),
                        Center(
                          child: Text(
                            'No career goals yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Start planning your future career.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: careerGoals.length,
                      itemBuilder: (context, index) {
                        return buildGoalCard(careerGoals[index]);
                      },
                    ),
            ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showGoalForm();
        },
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Goal'),
      ),
    );
  }
}
