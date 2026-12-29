import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/errors/api_exception.dart';
import '../models/user_model.dart';

/// The photo of [user], or their initials while there is none.
class UserAvatar extends StatelessWidget {
  final ApiUser user;
  final double radius;
  const UserAvatar({super.key, required this.user, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final url = user.avatarUrl ?? '';
    final first = user.firstName.isNotEmpty ? user.firstName : user.fullName;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.crimsonSoft,
      foregroundImage: url.isEmpty ? null : NetworkImage(url),
      onForegroundImageError: url.isEmpty ? null : (_, __) {},
      child: Text(
        '${first.isEmpty ? '' : first[0]}${user.lastName.isEmpty ? '' : user.lastName[0]}'
            .toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: radius * 0.7,
          fontWeight: FontWeight.w600,
          color: AppTheme.crimsonPrimary,
        ),
      ),
    );
  }
}

/// "Profile photo" card shown on every portal's profile page (website: Add / Change / Remove photo).
/// Uploads to POST users/me/avatar (JPEG/PNG/WebP) and removes with DELETE users/me/avatar.
class ProfilePhotoCard extends StatefulWidget {
  final ApiUser? user;
  final ValueChanged<String?>? onChanged;
  const ProfilePhotoCard({super.key, required this.user, this.onChanged});

  @override
  State<ProfilePhotoCard> createState() => _ProfilePhotoCardState();
}

class _ProfilePhotoCardState extends State<ProfilePhotoCard> {
  String? _url;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _url = widget.user?.avatarUrl;
  }

  @override
  void didUpdateWidget(covariant ProfilePhotoCard old) {
    super.didUpdateWidget(old);
    if (widget.user?.avatarUrl != old.user?.avatarUrl) {
      _url = widget.user?.avatarUrl;
    }
  }

  String get _initials {
    final u = widget.user;
    if (u == null) return '?';
    final f = u.firstName.isNotEmpty ? u.firstName : u.fullName;
    final l = u.lastName;
    return '${f.isNotEmpty ? f[0] : ''}${l.isNotEmpty ? l[0] : ''}'
        .toUpperCase();
  }

  Future<void> _pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      _toast('The photo must be 2 MB or smaller.');
      return;
    }
    await _run(() async {
      final url = await ApiClient().uploadUserAvatar(bytes, file.name);
      if (mounted) setState(() => _url = url);
      widget.onChanged?.call(url);
    }, 'Profile photo updated.');
  }

  Future<void> _remove() => _run(() async {
    await ApiClient().deleteUserAvatar();
    if (mounted) setState(() => _url = null);
    widget.onChanged?.call(null);
  }, 'Profile photo removed.');

  Future<void> _run(Future<void> Function() action, String ok) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await action();
      _toast(ok);
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Could not update the photo. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  void _chooseSource() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pick(ImageSource.camera);
              },
            ),
            if (_url != null)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.errorRed,
                ),
                title: Text(
                  'Remove photo',
                  style: TextStyle(color: AppTheme.errorRed),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _remove();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: AppTheme.crimsonSoft,
                backgroundImage: (_url != null && _url!.isNotEmpty)
                    ? NetworkImage(_url!)
                    : null,
                onBackgroundImageError: (_url != null && _url!.isNotEmpty)
                    ? (_, _) {}
                    : null,
                child: (_url == null || _url!.isEmpty)
                    ? Text(
                        _initials,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.crimsonPrimary,
                        ),
                      )
                    : null,
              ),
              if (_busy)
                const Positioned.fill(
                  child: CircleAvatar(
                    backgroundColor: Colors.black38,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Profile photo',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  'Add a photo so teammates and coordinators recognize you across portals and chats.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _chooseSource,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: Text(
                    _url == null ? 'Add photo' : 'Change photo',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
