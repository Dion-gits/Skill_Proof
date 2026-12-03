import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/cloudinary_upload_service.dart';
import '../widgets/load_error_view.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.onLogout,
    this.showAppBar = true,
  });

  final VoidCallback onLogout;
  final bool showAppBar;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color primaryPurple = Color(0xFF7B3FE4);
  static const Color lightPurple = Color(0xFFF3EDFF);

  final _supabase = Supabase.instance.client;
  final _imagePicker = ImagePicker();
  final _cloudinary = CloudinaryUploadService();
  final _nameController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  String? _email;
  String? _userId;
  String? _createdAt;
  bool _loadFailed = false;
  bool _isUploadingAvatar = false;
  Uint8List? _selectedAvatarBytes;
  String? _selectedAvatarName;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('Please sign in again.');

      final profile = await _supabase
          .from('profiles')
          .select('id, full_name, avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _nameController.text =
            (profile?['full_name'] ?? user.userMetadata?['full_name'] ?? '')
                .toString();
        _email = user.email;
        _userId = user.id;
        _createdAt = user.createdAt;
        _avatarUrl = profile?['avatar_url']?.toString();
        _isLoading = false;
        _loadFailed = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Please enter your name.');
      return;
    }

    final user = _supabase.auth.currentUser;
    if (user == null) {
      _showMessage('Please sign in again.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _supabase.from('profiles').upsert({
        'id': user.id,
        'full_name': name,
        'avatar_url': _avatarUrl,
      }, onConflict: 'id');
      await _supabase.auth.updateUser(
        UserAttributes(data: {'full_name': name}),
      );

      if (!mounted) return;
      _showMessage('Profile updated.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Unable to save your profile. Please try again.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickProfilePhoto() async {
    if (_isUploadingAvatar || _isSaving) return;
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;

      final extension = image.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png'}.contains(extension)) {
        _showMessage('Choose a JPG, JPEG, or PNG profile photo.');
        return;
      }
      if (await image.length() > 5 * 1024 * 1024) {
        if (mounted) _showMessage('Choose a photo smaller than 5 MB.');
        return;
      }

      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedAvatarBytes = bytes;
        _selectedAvatarName = image.name;
      });
    } catch (error) {
      if (mounted) _showMessage('Could not select a photo: $error');
    }
  }

  Future<void> _uploadProfilePhoto() async {
    final bytes = _selectedAvatarBytes;
    final filename = _selectedAvatarName;
    final user = _supabase.auth.currentUser;
    if (_isUploadingAvatar || _isSaving) return;
    if (bytes == null || filename == null) {
      _showMessage('Choose a photo first.');
      return;
    }
    if (user == null) {
      _showMessage('Please sign in again before uploading a photo.');
      return;
    }

    setState(() => _isUploadingAvatar = true);
    try {
      final uploadedUrl = await _cloudinary.uploadImageBytes(bytes, filename);
      await _supabase
          .from('profiles')
          .update({'avatar_url': uploadedUrl})
          .eq('id', user.id);

      if (!mounted) return;
      setState(() {
        _avatarUrl = uploadedUrl;
        _selectedAvatarBytes = null;
        _selectedAvatarName = null;
      });
      _showMessage('Profile photo updated.');
    } catch (error) {
      if (mounted) _showMessage('Could not update profile photo: $error');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _detailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: primaryPurple),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 4),
                SelectableText(value, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ],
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
                'Profile',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.white,
              foregroundColor: primaryPurple,
              elevation: 0,
              actions: [
                IconButton(
                  onPressed: _isLoading ? null : _loadProfile,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh profile',
                ),
              ],
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryPurple))
          : _loadFailed
          ? LoadErrorView(
              message: 'Could not load your profile. Check your connection and try again.',
              onRetry: _loadProfile,
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: lightPurple),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: lightPurple,
                        backgroundImage: _selectedAvatarBytes != null
                            ? MemoryImage(_selectedAvatarBytes!)
                            : _avatarUrl != null && _avatarUrl!.isNotEmpty
                            ? NetworkImage(_avatarUrl!)
                            : null,
                        onBackgroundImageError: _avatarUrl == null
                            ? null
                            : (error, stackTrace) {},
                        child:
                            _selectedAvatarBytes == null &&
                                (_avatarUrl == null || _avatarUrl!.isEmpty)
                            ? const Icon(
                                Icons.person_outline,
                                color: primaryPurple,
                                size: 48,
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        onPressed: _isUploadingAvatar || _isSaving
                            ? null
                            : _pickProfilePhoto,
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(
                          _selectedAvatarBytes == null
                              ? 'Choose profile photo'
                              : 'Choose a different photo',
                        ),
                      ),
                      if (_selectedAvatarBytes != null) ...[
                        Text(
                          _selectedAvatarName ?? 'Photo selected',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FilledButton.icon(
                          onPressed: _isUploadingAvatar || _isSaving
                              ? null
                              : _uploadProfilePhoto,
                          icon: _isUploadingAvatar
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
                            _isUploadingAvatar ? 'Uploading…' : 'Upload photo',
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        _nameController.text.isEmpty
                            ? 'Your Profile'
                            : _nameController.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (_email != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _email!,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: lightPurple),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Personal information',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Full name',
                          prefixIcon: const Icon(
                            Icons.person_outline,
                            color: primaryPurple,
                          ),
                          filled: true,
                          fillColor: lightPurple,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _isSaving || _isUploadingAvatar
                            ? null
                            : _saveProfile,
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryPurple,
                          foregroundColor: Colors.white,
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_isSaving ? 'Saving…' : 'Save changes'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: lightPurple),
                  ),
                  child: Column(
                    children: [
                      if (_email != null)
                        _detailRow(
                          icon: Icons.email_outlined,
                          label: 'Account email',
                          value: _email!,
                        ),
                      if (_userId != null)
                        _detailRow(
                          icon: Icons.fingerprint,
                          label: 'Account ID',
                          value: _userId!,
                        ),
                      if (_createdAt != null)
                        _detailRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Member since',
                          value: _createdAt!.split('T').first,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: widget.onLogout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                ),
              ],
            ),
    );
  }
}
