
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final supabase = Supabase.instance.client;

  static const Color primaryPurple = Color(0xFF7B3FE4);

  List<Map<String, dynamic>> projects = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchProjects();
  }

  // READ: Fetch projects from Supabase
  Future<void> fetchProjects() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        if (mounted) {
          setState(() => isLoading = false);
        }
        return;
      }

      final response = await supabase
          .from('projects')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        projects = List<Map<String, dynamic>>.from(response);
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading projects: $e')),
      );
    }
  }

  // OPEN PROJECT LINKS
  Future<void> openProjectLink(String url) async {
    try {
      final uri = Uri.parse(url.trim());

      if (!uri.hasScheme ||
          (uri.scheme != 'https' && uri.scheme != 'http')) {
        throw Exception('Invalid URL');
      }

      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the link.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid project URL.')),
      );
    }
  }

  // CREATE AND UPDATE: Add or edit project
  Future<void> _showProjectForm({
    Map<String, dynamic>? project,
  }) async {
    final isEditing = project != null;

    final titleController = TextEditingController(
      text: project?['title'] ?? '',
    );

    final descriptionController = TextEditingController(
      text: project?['description'] ?? '',
    );

    final technologiesController = TextEditingController(
      text: (project?['technologies'] as List? ?? []).join(', '),
    );

    final projectUrlController = TextEditingController(
      text: project?['project_url'] ?? '',
    );

    final githubUrlController = TextEditingController(
      text: project?['github_url'] ?? '',
    );

    String status = project?['status'] ?? 'In Progress';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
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
                      isEditing ? 'Edit Project' : 'Add New Project',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // PROJECT TITLE
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Project Title',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // DESCRIPTION
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // TECHNOLOGIES
                    TextField(
                      controller: technologiesController,
                      decoration: const InputDecoration(
                        labelText: 'Technologies Used',
                        hintText: 'Flutter, Dart, Supabase',
                        helperText: 'Separate technologies with commas.',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // PROJECT URL
                    TextField(
                      controller: projectUrlController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Project URL (Optional)',
                        hintText: 'https://example.com',
                        prefixIcon: Icon(Icons.language),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // GITHUB URL
                    TextField(
                      controller: githubUrlController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'GitHub Repository URL (Optional)',
                        hintText: 'https://github.com/username/repository',
                        prefixIcon: Icon(Icons.code),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // PROJECT STATUS
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(
                        labelText: 'Project Status',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        'Planning',
                        'In Progress',
                        'Completed',
                        'On Hold',
                      ].map((value) {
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

                    // SAVE BUTTON
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () async {
                          if (titleController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(sheetContext).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a project title.'),
                              ),
                            );
                            return;
                          }

                          final user = supabase.auth.currentUser;

                          if (user == null) return;

                          final technologies = technologiesController.text
                              .split(',')
                              .map((tech) => tech.trim())
                              .where((tech) => tech.isNotEmpty)
                              .toList();

                          final projectData = {
                            'title': titleController.text.trim(),
                            'description':
                                descriptionController.text.trim().isEmpty
                                    ? null
                                    : descriptionController.text.trim(),
                            'technologies': technologies,
                            'project_url':
                                projectUrlController.text.trim().isEmpty
                                    ? null
                                    : projectUrlController.text.trim(),
                            'github_url':
                                githubUrlController.text.trim().isEmpty
                                    ? null
                                    : githubUrlController.text.trim(),
                            'status': status,
                          };

                          try {
                            if (isEditing) {
                              // UPDATE PROJECT
                              await supabase
                                  .from('projects')
                                  .update(projectData)
                                  .eq('id', project['id'])
                                  .eq('user_id', user.id);
                            } else {
                              // CREATE PROJECT
                              await supabase.from('projects').insert({
                                ...projectData,
                                'user_id': user.id,
                              });
                            }

                            if (!mounted) return;

                            Navigator.pop(sheetContext);

                            await fetchProjects();

                            if (!mounted) return;

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isEditing
                                      ? 'Project updated successfully!'
                                      : 'Project added successfully!',
                                ),
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Error saving project: $e'),
                              ),
                            );
                          }
                        },
                        child: Text(
                          isEditing ? 'Update Project' : 'Save Project',
                        ),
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

    titleController.dispose();
    descriptionController.dispose();
    technologiesController.dispose();
    projectUrlController.dispose();
    githubUrlController.dispose();
  }

  // DELETE: Delete project from Supabase
  Future<void> _deleteProject(Map<String, dynamic> project) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Project'),
          content: Text(
            'Are you sure you want to delete "${project['title']}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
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
          .from('projects')
          .delete()
          .eq('id', project['id'])
          .eq('user_id', user.id);

      await fetchProjects();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Project deleted successfully!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting project: $e')),
      );
    }
  }

  // PROJECT CARD
  Widget projectCard(Map<String, dynamic> project) {
    final technologies = project['technologies'] as List? ?? [];

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TITLE AND ACTION BUTTONS
            Row(
              children: [
                Expanded(
                  child: Text(
                    project['title'] ?? 'Untitled Project',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                IconButton(
                  onPressed: () {
                    _showProjectForm(project: project);
                  },
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: primaryPurple,
                  ),
                  tooltip: 'Edit Project',
                ),

                IconButton(
                  onPressed: () {
                    _deleteProject(project);
                  },
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  tooltip: 'Delete Project',
                ),
              ],
            ),

            // DESCRIPTION
            if (project['description'] != null &&
                project['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(project['description']),
            ],

            const SizedBox(height: 12),

            // STATUS
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: primaryPurple.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                project['status'] ?? 'In Progress',
                style: const TextStyle(
                  color: primaryPurple,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),

            // TECHNOLOGIES
            if (technologies.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Technologies',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: technologies.map<Widget>((tech) {
                  return Chip(
                    label: Text(tech.toString()),
                    backgroundColor: const Color(0xFFF3EDFF),
                  );
                }).toList(),
              ),
            ],

            // LIVE PROJECT LINK
            if (project['project_url'] != null &&
                project['project_url'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              InkWell(
                onTap: () => openProjectLink(
                  project['project_url'].toString(),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.language,
                      color: primaryPurple,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'View Live Project',
                      style: TextStyle(
                        color: primaryPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // GITHUB LINK
            if (project['github_url'] != null &&
                project['github_url'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              InkWell(
                onTap: () => openProjectLink(
                  project['github_url'].toString(),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.code,
                      color: primaryPurple,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'View GitHub Repository',
                      style: TextStyle(
                        color: primaryPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // MAIN SCREEN
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FF),

      appBar: AppBar(
        title: const Text(
          'My Projects',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: primaryPurple,
              ),
            )
          : RefreshIndicator(
              onRefresh: fetchProjects,
              color: primaryPurple,
              child: projects.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 150),
                        Icon(
                          Icons.folder_open_outlined,
                          size: 70,
                          color: primaryPurple,
                        ),
                        SizedBox(height: 16),
                        Center(
                          child: Text(
                            'No Projects Yet',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Start adding projects to showcase your work.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: projects.length,
                      itemBuilder: (context, index) {
                        return projectCard(projects[index]);
                      },
                    ),
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showProjectForm();
        },
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}
