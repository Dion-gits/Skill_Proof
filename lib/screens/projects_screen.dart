import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloudinary_upload_service.dart';
import '../widgets/load_error_view.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final supabase = Supabase.instance.client;
  final PageController _projectCarouselController = PageController(
    viewportFraction: 0.88,
  );
  final ImagePicker _imagePicker = ImagePicker();
  final CloudinaryUploadService _cloudinary = CloudinaryUploadService();

  static const Color primaryPurple = Color(0xFF7B3FE4);

  List<Map<String, dynamic>> projects = [];
  bool isLoading = true;
  String? loadError;

  @override
  void dispose() {
    _projectCarouselController.dispose();
    super.dispose();
  }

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
          setState(() {
            isLoading = false;
            loadError = 'Please sign in again to load your projects.';
          });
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
        loadError = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError =
            'Could not load projects. Check your connection and try again.';
      });
    }
  }

  // OPEN PROJECT LINKS
  Future<void> openProjectLink(String url) async {
    try {
      final uri = Uri.parse(url.trim());

      if (!uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http')) {
        throw Exception('Invalid URL');
      }

      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the link.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Invalid project URL.')));
    }
  }

  // CREATE AND UPDATE: Add or edit project
  Future<void> _showProjectForm({Map<String, dynamic>? project}) async {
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
    String? imageUrl = project?['image_url']?.toString();
    bool isSelectingImage = false;
    bool isUploadingImage = false;
    bool isSaving = false;
    String? formError;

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

                    // PROJECT COVER IMAGE
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: SizedBox(
                        height: 170,
                        width: double.infinity,
                        child: imageUrl == null || imageUrl!.isEmpty
                            ? Container(
                                color: const Color(0xFFF3EDFF),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.add_photo_alternate_outlined,
                                      color: primaryPurple,
                                      size: 36,
                                    ),
                                    SizedBox(height: 8),
                                    Text('Add a cover image'),
                                  ],
                                ),
                              )
                            : Image.network(
                                imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      color: const Color(0xFFF3EDFF),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: primaryPurple,
                                        size: 36,
                                      ),
                                    ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                isSelectingImage || isUploadingImage || isSaving
                                ? null
                                : () async {
                                    if (!CloudinaryUploadService.isConfigured) {
                                      setModalState(() {
                                        formError = 'Cloudinary upload is not configured.';
                                      });
                                      return;
                                    }

                                    try {
                                      setModalState(() {
                                        isSelectingImage = true;
                                        formError = null;
                                      });
                                      final image = await _imagePicker
                                          .pickImage(
                                            source: ImageSource.gallery,
                                            maxWidth: 1600,
                                            imageQuality: 85,
                                          );
                                      if (image == null) return;
                                      if (!sheetContext.mounted) return;

                                      setModalState(() {
                                        isSelectingImage = false;
                                        isUploadingImage = true;
                                      });
                                      final uploadedUrl = await _cloudinary
                                          .uploadImage(image);
                                      if (!sheetContext.mounted) return;
                                      setModalState(() {
                                        imageUrl = uploadedUrl;
                                        isUploadingImage = false;
                                        formError = null;
                                      });
                                    } catch (error) {
                                      if (!sheetContext.mounted) return;
                                      setModalState(() {
                                        isSelectingImage = false;
                                        isUploadingImage = false;
                                        formError =
                                            'Image upload failed: $error';
                                      });
                                    } finally {
                                      if (sheetContext.mounted) {
                                        setModalState(() {
                                          isSelectingImage = false;
                                          isUploadingImage = false;
                                        });
                                      }
                                    }
                                  },
                            icon: isSelectingImage || isUploadingImage
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_outlined),
                            label: Text(
                              isSelectingImage || isUploadingImage
                                  ? isSelectingImage
                                        ? 'Selecting…'
                                        : 'Uploading…'
                                  : imageUrl == null || imageUrl!.isEmpty
                                  ? 'Choose image'
                                  : 'Change image',
                            ),
                          ),
                        ),
                        if (imageUrl != null && imageUrl!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Remove cover image',
                            onPressed:
                                isSelectingImage || isUploadingImage || isSaving
                                ? null
                                : () => setModalState(() => imageUrl = null),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ],
                    ),
                    if (formError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        formError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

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
                      items: ['Planning', 'In Progress', 'Completed', 'On Hold']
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
                        onPressed:
                            isSaving || isSelectingImage || isUploadingImage
                            ? null
                            : () async {
                                if (titleController.text.trim().isEmpty) {
                                  setModalState(
                                    () => formError =
                                        'Please enter a project title.',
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
                                  'image_url': imageUrl,
                                  'status': status,
                                };

                                try {
                                  setModalState(() {
                                    isSaving = true;
                                    formError = null;
                                  });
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

                                  if (!sheetContext.mounted) return;

                                  Navigator.pop(sheetContext);

                                  await fetchProjects();

                                  if (!mounted) return;

                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isEditing
                                            ? 'Project updated successfully!'
                                            : 'Project added successfully!',
                                      ),
                                    ),
                                  );
                                } catch (e) {
                                  if (!sheetContext.mounted) return;
                                  setModalState(() {
                                    isSaving = false;
                                    formError = 'Could not save project: $e';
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
                            : Text(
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
              style: TextButton.styleFrom(foregroundColor: Colors.red),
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
        const SnackBar(content: Text('Project deleted successfully!')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error deleting project: $e')));
    }
  }

  Widget _featuredProjectCard(Map<String, dynamic> project) {
    final imageUrl = project['image_url']?.toString();
    final projectUrl = project['project_url']?.toString();
    final githubUrl = project['github_url']?.toString();
    final link = projectUrl != null && projectUrl.isNotEmpty
        ? projectUrl
        : githubUrl != null && githubUrl.isNotEmpty
        ? githubUrl
        : null;
    final rawTechnologies = project['technologies'];
    final technologies = rawTechnologies is List
        ? rawTechnologies.map((item) => item.toString()).take(3).join(' · ')
        : '';

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl != null && imageUrl.isNotEmpty)
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _projectImagePlaceholder(),
              )
            else
              _projectImagePlaceholder(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x10000000),
                    Color(0x26000000),
                    Color(0xE6000000),
                  ],
                  stops: [0, 0.42, 1],
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white38),
                ),
                child: const Text(
                  'PROJECT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project['title']?.toString() ?? 'Untitled project',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (technologies.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      technologies,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 13),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: link == null
                          ? null
                          : () => openProjectLink(link),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: primaryPurple,
                        disabledBackgroundColor: Colors.white70,
                        disabledForegroundColor: Colors.black45,
                      ),
                      icon: const Icon(Icons.arrow_outward, size: 17),
                      label: const Text('See more'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectImagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9275C4), Color(0xFF4D3674)],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.auto_awesome_outlined,
          color: Colors.white70,
          size: 42,
        ),
      ),
    );
  }

  // PROJECT CARD
  Widget projectCard(Map<String, dynamic> project) {
    final technologies = project['technologies'] as List? ?? [];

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
                  icon: const Icon(Icons.edit_outlined, color: primaryPurple),
                  tooltip: 'Edit Project',
                ),

                IconButton(
                  onPressed: () {
                    _deleteProject(project);
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                onTap: () => openProjectLink(project['project_url'].toString()),
                child: const Row(
                  children: [
                    Icon(Icons.language, color: primaryPurple, size: 20),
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
                onTap: () => openProjectLink(project['github_url'].toString()),
                child: const Row(
                  children: [
                    Icon(Icons.code, color: primaryPurple, size: 20),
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

      appBar: widget.showAppBar
          ? AppBar(
              title: const Text(
                'My Projects',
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
          ? LoadErrorView(message: loadError!, onRetry: fetchProjects)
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
                  : CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Featured work',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Swipe through your projects and open a live preview.',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 268,
                            child: PageView.builder(
                              controller: _projectCarouselController,
                              itemCount: projects.length,
                              itemBuilder: (context, index) =>
                                  _featuredProjectCard(projects[index]),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 20, 18, 4),
                            child: Text(
                              'All projects',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => projectCard(projects[index]),
                              childCount: projects.length,
                            ),
                          ),
                        ),
                      ],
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
