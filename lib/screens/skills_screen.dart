import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/load_error_view.dart';

class SkillsScreen extends StatefulWidget {
  const SkillsScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends State<SkillsScreen> {
  final supabase = Supabase.instance.client;

  static const Color primaryPurple = Color(0xFF7B3FE4);

  List<Map<String, dynamic>> skills = [];
  bool isLoading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    fetchSkills();
  }

  // READ: Fetch skills from Supabase
  Future<void> fetchSkills() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        if (!mounted) return;
        setState(() {
          isLoading = false;
          loadError = 'Please sign in again to load your skills.';
        });
        return;
      }

      final response = await supabase
          .from('skills')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        skills = List<Map<String, dynamic>>.from(response);
        isLoading = false;
        loadError = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError =
            'Could not load skills. Check your connection and try again.';
      });
    }
  }

  // CREATE AND UPDATE: Show Add/Edit form
  Future<void> _showSkillForm({Map<String, dynamic>? skill}) async {
    final isEditing = skill != null;

    final nameController = TextEditingController(
      text: skill?['skill_name'] ?? '',
    );

    final categoryController = TextEditingController(
      text: skill?['category'] ?? '',
    );

    final descriptionController = TextEditingController(
      text: skill?['description'] ?? '',
    );

    String proficiency = skill?['proficiency'] ?? 'Beginner';
    String status = skill?['status'] ?? 'Learning';
    bool isSaving = false;
    String? formError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEditing ? 'Edit Skill' : 'Add New Skill',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Skill Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextField(
                      controller: categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        hintText: 'Example: Programming',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      value: proficiency,
                      decoration: const InputDecoration(
                        labelText: 'Proficiency',
                        border: OutlineInputBorder(),
                      ),
                      items: ['Beginner', 'Intermediate', 'Advanced', 'Expert']
                          .map((value) {
                            return DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            );
                          })
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setModalState(() {
                            proficiency = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: ['Learning', 'Practicing', 'Proficient'].map((
                        value,
                      ) {
                        return DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setModalState(() {
                            status = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    if (formError != null) ...[
                      Text(
                        formError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (nameController.text.trim().isEmpty) {
                                  setModalState(
                                    () => formError =
                                        'Please enter a skill name.',
                                  );
                                  return;
                                }

                                final user = supabase.auth.currentUser;

                                if (user == null) {
                                  setModalState(
                                    () => formError =
                                        'Please sign in again before saving.',
                                  );
                                  return;
                                }

                                final skillData = {
                                  'skill_name': nameController.text.trim(),
                                  'category':
                                      categoryController.text.trim().isEmpty
                                      ? null
                                      : categoryController.text.trim(),
                                  'description':
                                      descriptionController.text.trim().isEmpty
                                      ? null
                                      : descriptionController.text.trim(),
                                  'proficiency': proficiency,
                                  'status': status,
                                };

                                try {
                                  setModalState(() {
                                    isSaving = true;
                                    formError = null;
                                  });
                                  if (isEditing) {
                                    await supabase
                                        .from('skills')
                                        .update(skillData)
                                        .eq('id', skill['id'])
                                        .eq('user_id', user.id);
                                  } else {
                                    await supabase.from('skills').insert({
                                      ...skillData,
                                      'user_id': user.id,
                                    });
                                  }

                                  if (!context.mounted) return;

                                  Navigator.pop(context);

                                  await fetchSkills();

                                  if (!mounted) return;

                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isEditing
                                                ? 'Skill updated successfully!'
                                                : 'Skill added successfully!',
                                          ),
                                        ),
                                      );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  setModalState(() {
                                    isSaving = false;
                                    formError = 'Could not save skill: $e';
                                  });
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(isEditing ? 'Update Skill' : 'Save Skill'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameController.dispose();
    categoryController.dispose();
    descriptionController.dispose();
  }

  // DELETE: Show confirmation dialog and delete skill
  Future<void> _deleteSkill(Map<String, dynamic> skill) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Skill'),
          content: Text(
            'Are you sure you want to delete "${skill['skill_name']}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    final user = supabase.auth.currentUser;

    if (user == null) return;

    try {
      await supabase
          .from('skills')
          .delete()
          .eq('id', skill['id'])
          .eq('user_id', user.id);

      await fetchSkills();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Skill deleted successfully!')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error deleting skill: $e')));
    }
  }

  // SKILL CARD
  Widget _skillCard(Map<String, dynamic> skill) {
    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    skill['skill_name'] ?? 'Unnamed Skill',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    _showSkillForm(skill: skill);
                  },
                  icon: const Icon(Icons.edit_outlined, color: primaryPurple),
                  tooltip: 'Edit Skill',
                ),
                IconButton(
                  onPressed: () {
                    _deleteSkill(skill);
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: 'Delete Skill',
                ),
              ],
            ),

            if (skill['category'] != null &&
                skill['category'].toString().isNotEmpty)
              Text(
                skill['category'],
                style: const TextStyle(color: Colors.grey),
              ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildTag(skill['proficiency'] ?? 'Beginner', primaryPurple),
                _buildTag(skill['status'] ?? 'Learning', Colors.teal),
              ],
            ),

            if (skill['description'] != null &&
                skill['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(skill['description']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FF),
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text(
                'My Skills',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
            )
          : null,
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryPurple))
          : loadError != null
          ? LoadErrorView(message: loadError!, onRetry: fetchSkills)
          : RefreshIndicator(
              onRefresh: fetchSkills,
              color: primaryPurple,
              child: skills.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 150),
                        Icon(
                          Icons.psychology_outlined,
                          size: 70,
                          color: primaryPurple,
                        ),
                        SizedBox(height: 16),
                        Center(
                          child: Text(
                            'No Skills Yet',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Start adding your skills to build your profile.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: skills.length,
                      itemBuilder: (context, index) {
                        return _skillCard(skills[index]);
                      },
                    ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showSkillForm();
        },
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}
