import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloudinary_upload_service.dart';
import '../widgets/load_error_view.dart';

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  final supabase = Supabase.instance.client;
  final ImagePicker _imagePicker = ImagePicker();
  final CloudinaryUploadService _cloudinary = CloudinaryUploadService();

  List<Map<String, dynamic>> certificates = [];
  bool isLoading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    loadCertificates();
  }

  Future<void> loadCertificates() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        if (!mounted) return;
        setState(() {
          isLoading = false;
          loadError = 'Please sign in again to load your certificates.';
        });
        return;
      }

      final response = await supabase
          .from('certificates')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        certificates = List<Map<String, dynamic>>.from(response);
        isLoading = false;
        loadError = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError =
            'Could not load certificates. Check your connection and try again.';
      });
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String formatDate(String? date) {
    if (date == null || date.isEmpty) return 'Not specified';

    try {
      final parsed = DateTime.parse(date);
      return '${parsed.month}/${parsed.day}/${parsed.year}';
    } catch (_) {
      return date;
    }
  }

  Future<void> openLink(String link) async {
    if (link.trim().isEmpty) return;

    try {
      final uri = Uri.parse(
        link.startsWith('http://') || link.startsWith('https://')
            ? link
            : 'https://$link',
      );

      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        showMessage('Unable to open link.');
      }
    } catch (e) {
      if (mounted) showMessage('Invalid link.');
    }
  }

  Future<void> showCertificateForm({Map<String, dynamic>? certificate}) async {
    final isEditing = certificate != null;

    final titleController = TextEditingController(
      text: certificate?['title'] ?? '',
    );
    final issuerController = TextEditingController(
      text: certificate?['issuer'] ?? '',
    );
    final descriptionController = TextEditingController(
      text: certificate?['description'] ?? '',
    );
    final certificateUrlController = TextEditingController(
      text: certificate?['certificate_url'] ?? '',
    );
    final verificationUrlController = TextEditingController(
      text: certificate?['verification_url'] ?? '',
    );
    String? imageUrl = certificate?['image_url']?.toString();

    DateTime? issueDate = certificate?['issue_date'] != null
        ? DateTime.tryParse(certificate!['issue_date'])
        : null;

    DateTime? expirationDate = certificate?['expiration_date'] != null
        ? DateTime.tryParse(certificate!['expiration_date'])
        : null;

    bool isSaving = false;
    bool isSelectingImage = false;
    bool isUploadingImage = false;
    String? formFeedback;
    bool formFeedbackIsError = false;
    Uint8List? selectedImageBytes;
    String? selectedImageName;
    String? imagePickerError;
    bool hasPendingImageUpload = false;

    String dateToDatabase(DateTime? date) {
      if (date == null) return '';
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }

    String dateToDisplay(DateTime? date) {
      if (date == null) return 'Select date';

      return '${date.month}/${date.day}/${date.year}';
    }

    Future<void> pickDate(bool isIssueDate, StateSetter updateSheet) async {
      final selected = await showDatePicker(
        context: context,
        initialDate:
            (isIssueDate ? issueDate : expirationDate) ?? DateTime.now(),
        firstDate: DateTime(1950),
        lastDate: DateTime(2100),
      );

      if (selected != null) {
        updateSheet(() {
          if (isIssueDate) {
            issueDate = selected;
          } else {
            expirationDate = selected;
          }
        });
      }
    }

    Future<void> selectCertificateImage(
      StateSetter updateSheet,
      BuildContext sheetContext,
    ) async {
      if (isSelectingImage || isUploadingImage || isSaving) return;
      updateSheet(() {
        isSelectingImage = true;
        imagePickerError = null;
      });

      try {
        final image = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          imageQuality: 85,
        );
        if (image == null) return;

        final extension = image.name.split('.').last.toLowerCase();
        if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
          if (sheetContext.mounted) {
            updateSheet(
              () => imagePickerError = 'Select a JPG, JPEG, or PNG image.',
            );
          }
          return;
        }

        const maxBytes = 5 * 1024 * 1024;
        if (await image.length() > maxBytes) {
          if (sheetContext.mounted) {
            updateSheet(
              () => imagePickerError = 'Select an image smaller than 5 MB.',
            );
          }
          return;
        }

        final bytes = await image.readAsBytes();
        if (!sheetContext.mounted) return;
        updateSheet(() {
          selectedImageBytes = bytes;
          selectedImageName = image.name;
          imagePickerError = null;
          hasPendingImageUpload = true;
        });
      } catch (error) {
        if (sheetContext.mounted) {
          updateSheet(
            () => imagePickerError =
                'Could not open the image picker. Fully stop and restart '
                'the app, then try again. Details: $error',
          );
        }
      } finally {
        if (sheetContext.mounted) {
          updateSheet(() => isSelectingImage = false);
        }
      }
    }

    Future<void> uploadSelectedCertificateImage(
      StateSetter updateSheet,
      BuildContext sheetContext,
    ) async {
      final bytes = selectedImageBytes;
      final filename = selectedImageName;
      if (bytes == null || filename == null || isUploadingImage || isSaving) {
        return;
      }

      updateSheet(() => isUploadingImage = true);
      try {
        final uploadedUrl = await _cloudinary.uploadImageBytes(bytes, filename);
        if (!sheetContext.mounted) return;
        updateSheet(() {
          imageUrl = uploadedUrl;
          hasPendingImageUpload = false;
          formFeedback = 'Image uploaded. Save the certificate to attach it.';
          formFeedbackIsError = false;
        });
      } catch (error) {
        if (!sheetContext.mounted) return;
        updateSheet(() {
          formFeedback = 'Image upload failed: $error';
          formFeedbackIsError = true;
        });
      } finally {
        if (sheetContext.mounted) {
          updateSheet(() => isUploadingImage = false);
        }
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, updateSheet) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.9,
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEditing ? 'Edit Certificate' : 'Add Certificate',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF7B3FE4),
                        ),
                      ),
                      IconButton(
                        onPressed:
                            isSaving || isSelectingImage || isUploadingImage
                            ? null
                            : () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),

                  const Divider(),

                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          buildLabel('Certificate Title *'),
                          buildTextField(
                            titleController,
                            'Enter certificate title',
                          ),

                          buildLabel('Issuing Organization *'),
                          buildTextField(
                            issuerController,
                            'Enter organization name',
                          ),

                          buildLabel('Description'),
                          buildTextField(
                            descriptionController,
                            'Enter description',
                            maxLines: 3,
                          ),

                          buildLabel('Certificate Image'),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: double.infinity,
                              height: 210,
                              color: const Color(0xFFF7F4FB),
                              alignment: Alignment.center,
                              child: selectedImageBytes != null
                                  ? Image.memory(
                                      selectedImageBytes!,
                                      height: 210,
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Text(
                                                'Unable to preview this image.',
                                              ),
                                    )
                                  : imageUrl != null && imageUrl!.isNotEmpty
                                  ? Image.network(
                                      imageUrl!,
                                      height: 210,
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Text(
                                                'Unable to load this image.',
                                              ),
                                    )
                                  : const Text(
                                      'Your image preview will appear here.',
                                    ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            selectedImageName ??
                                (imageUrl == null
                                    ? 'No image selected'
                                    : 'Current certificate image'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed:
                                isSelectingImage || isUploadingImage || isSaving
                                ? null
                                : () => selectCertificateImage(
                                    updateSheet,
                                    sheetContext,
                                  ),
                            icon: isSelectingImage
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_library_outlined),
                            label: Text(
                              isSelectingImage ? 'Selecting…' : 'Select image',
                            ),
                          ),
                          if (imagePickerError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              imagePickerError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          FilledButton.icon(
                            onPressed:
                                isSelectingImage ||
                                    isUploadingImage ||
                                    isSaving ||
                                    selectedImageBytes == null
                                ? null
                                : () => uploadSelectedCertificateImage(
                                    updateSheet,
                                    sheetContext,
                                  ),
                            icon: isUploadingImage
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.cloud_upload_outlined),
                            label: Text(
                              isUploadingImage ? 'Uploading…' : 'Upload image',
                            ),
                          ),
                          if (isUploadingImage) ...[
                            const SizedBox(height: 8),
                            const LinearProgressIndicator(),
                          ],
                          if (formFeedback != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              formFeedback!,
                              style: TextStyle(
                                color: formFeedbackIsError
                                    ? Theme.of(context).colorScheme.error
                                    : const Color(0xFF34734A),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          if (selectedImageBytes != null || imageUrl != null)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed:
                                    isSelectingImage ||
                                        isUploadingImage ||
                                        isSaving
                                    ? null
                                    : () => updateSheet(() {
                                        selectedImageBytes = null;
                                        selectedImageName = null;
                                        hasPendingImageUpload = false;
                                        imageUrl = null;
                                      }),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Remove image'),
                              ),
                            ),
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text(
                              'Choose a JPG, JPEG, or PNG under 5 MB. Preview it before uploading.',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ),

                          buildLabel('Issue Date'),
                          buildDateButton(
                            dateToDisplay(issueDate),
                            () => pickDate(true, updateSheet),
                          ),

                          buildLabel('Expiration Date'),
                          buildDateButton(
                            dateToDisplay(expirationDate),
                            () => pickDate(false, updateSheet),
                          ),

                          buildLabel('Certificate URL'),
                          buildTextField(
                            certificateUrlController,
                            'Enter certificate link',
                          ),

                          buildLabel('Verification URL'),
                          buildTextField(
                            verificationUrlController,
                            'Enter verification link',
                          ),

                          const SizedBox(height: 25),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed:
                                  isSaving ||
                                      isSelectingImage ||
                                      isUploadingImage
                                  ? null
                                  : () async {
                                      if (hasPendingImageUpload) {
                                        updateSheet(() {
                                          formFeedback = 'Upload the selected image before saving the certificate.';
                                          formFeedbackIsError = true;
                                        });
                                        return;
                                      }

                                      if (titleController.text.trim().isEmpty ||
                                          issuerController.text
                                              .trim()
                                              .isEmpty) {
                                        updateSheet(() {
                                          formFeedback = 'Enter both the certificate title and issuing organization.';
                                          formFeedbackIsError = true;
                                        });
                                        return;
                                      }

                                      final user = supabase.auth.currentUser;

                                      if (user == null) {
                                        updateSheet(() {
                                          formFeedback = 'Your session has expired. Sign in again and retry.';
                                          formFeedbackIsError = true;
                                        });
                                        return;
                                      }

                                      updateSheet(() {
                                        isSaving = true;
                                        formFeedback = null;
                                      });

                                      final data = {
                                        'title': titleController.text.trim(),
                                        'issuer': issuerController.text.trim(),
                                        'description':
                                            descriptionController.text
                                                .trim()
                                                .isEmpty
                                            ? null
                                            : descriptionController.text.trim(),
                                        'issue_date': issueDate == null
                                            ? null
                                            : dateToDatabase(issueDate),
                                        'expiration_date':
                                            expirationDate == null
                                            ? null
                                            : dateToDatabase(expirationDate),
                                        'certificate_url':
                                            certificateUrlController.text
                                                .trim()
                                                .isEmpty
                                            ? null
                                            : certificateUrlController.text
                                                  .trim(),
                                        'verification_url':
                                            verificationUrlController.text
                                                .trim()
                                                .isEmpty
                                            ? null
                                            : verificationUrlController.text
                                                  .trim(),
                                        'image_url': imageUrl,
                                      };

                                      try {
                                        if (isEditing) {
                                          await supabase
                                              .from('certificates')
                                              .update(data)
                                              .eq('id', certificate['id'])
                                              .eq('user_id', user.id);
                                        } else {
                                          await supabase
                                              .from('certificates')
                                              .insert({
                                                ...data,
                                                'user_id': user.id,
                                              });
                                        }

                                        if (!sheetContext.mounted || !mounted) {
                                          return;
                                        }

                                        Navigator.pop(sheetContext);
                                        await loadCertificates();
                                        if (!mounted) return;

                                        showMessage(
                                          isEditing
                                              ? 'Certificate updated successfully!'
                                              : 'Certificate added successfully!',
                                        );
                                      } catch (e) {
                                        if (!sheetContext.mounted || !mounted) {
                                          return;
                                        }
                                        updateSheet(() {
                                          isSaving = false;
                                          formFeedback =
                                              'Could not save certificate: $e';
                                          formFeedbackIsError = true;
                                        });
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF7B3FE4),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              child: isSaving
                                  ? const CircularProgressIndicator(
                                      color: Colors.white,
                                    )
                                  : Text(
                                      isEditing
                                          ? 'Update Certificate'
                                          : 'Save Certificate',
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    issuerController.dispose();
    descriptionController.dispose();
    certificateUrlController.dispose();
    verificationUrlController.dispose();
  }

  Widget buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 15, bottom: 7),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    );
  }

  Widget buildTextField(
    TextEditingController controller,
    String hint, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFF3EDFF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget buildDateButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.calendar_month),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF7B3FE4),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Future<void> deleteCertificate(Map<String, dynamic> certificate) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Certificate'),
        content: const Text(
          'Are you sure you want to delete this certificate?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      await supabase
          .from('certificates')
          .delete()
          .eq('id', certificate['id'])
          .eq('user_id', user.id);

      await loadCertificates();

      if (mounted) {
        showMessage('Certificate deleted successfully!');
      }
    } catch (e) {
      if (mounted) {
        showMessage('Error deleting certificate: $e');
      }
    }
  }

  Widget buildCertificateCard(Map<String, dynamic> certificate) {
    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EDFF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.workspace_premium,
                    color: Color(0xFF7B3FE4),
                    size: 28,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        certificate['title'] ?? 'Untitled Certificate',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        certificate['issuer'] ?? 'Unknown Issuer',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      showCertificateForm(certificate: certificate);
                    } else if (value == 'delete') {
                      deleteCertificate(certificate);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),

            if (certificate['image_url'] != null &&
                certificate['image_url'].toString().isNotEmpty) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  certificate['image_url'].toString(),
                  width: double.infinity,
                  height: 190,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 190,
                    width: double.infinity,
                    color: const Color(0xFFF3EDFF),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: Color(0xFF7B3FE4),
                      size: 36,
                    ),
                  ),
                ),
              ),
            ],

            if (certificate['description'] != null &&
                certificate['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(certificate['description']),
            ],

            const SizedBox(height: 15),

            Text(
              'Issue Date: ${formatDate(certificate['issue_date'])}',
              style: const TextStyle(fontSize: 13),
            ),

            const SizedBox(height: 5),

            Text(
              'Expiration Date: ${formatDate(certificate['expiration_date'])}',
              style: const TextStyle(fontSize: 13),
            ),

            if (certificate['certificate_url'] != null &&
                certificate['certificate_url'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => openLink(certificate['certificate_url']),
                icon: const Icon(Icons.open_in_new),
                label: const Text('View Certificate'),
              ),
            ],

            if (certificate['verification_url'] != null &&
                certificate['verification_url'].toString().isNotEmpty) ...[
              TextButton.icon(
                onPressed: () => openLink(certificate['verification_url']),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Verify Certificate'),
              ),
            ],
          ],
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
                'Certificates',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF7B3FE4),
              elevation: 0,
            )
          : null,

      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF7B3FE4)),
            )
          : loadError != null
          ? LoadErrorView(message: loadError!, onRetry: loadCertificates)
          : RefreshIndicator(
              onRefresh: loadCertificates,
              child: certificates.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Icon(
                          Icons.workspace_premium_outlined,
                          size: 75,
                          color: Color(0xFFBBA5E8),
                        ),
                        SizedBox(height: 15),
                        Center(
                          child: Text(
                            'No certificates yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 8),
                        Center(
                          child: Text(
                            'Add your certificates to showcase your achievements.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: certificates.length,
                      itemBuilder: (context, index) {
                        return buildCertificateCard(certificates[index]);
                      },
                    ),
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: () => showCertificateForm(),
        backgroundColor: const Color(0xFF7B3FE4),
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}
