import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../chat/chat_hub_screen.dart';
import '../communities/communities_screen.dart';

/// One "Community" tab for chats and clubs, switched with a segmented control in the app bar.
class CommunityHubScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  final int initial; // 0 chats, 1 clubs
  const CommunityHubScreen({super.key, this.onSelectTab, this.initial = 0});

  @override
  State<CommunityHubScreen> createState() => CommunityHubScreenState();
}

class CommunityHubScreenState extends State<CommunityHubScreen> {
  late int _index = widget.initial;
  final Set<int> _opened = {};

  void show(int i) => setState(() => _index = i);

  Widget _switcher() => SizedBox(
    height: 38,
    child: SegmentedButton<int>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        backgroundColor: AppTheme.surfaceElevated,
        selectedBackgroundColor: AppTheme.inkSurface,
        selectedForegroundColor: Colors.white,
        side: BorderSide(color: AppTheme.borderLight),
        shape: const StadiumBorder(),
      ),
      segments: const [
        ButtonSegment(
          value: 0,
          label: Text('Chats'),
          icon: Icon(Icons.chat_bubble_outline_rounded, size: 17),
        ),
        ButtonSegment(
          value: 1,
          label: Text('Clubs'),
          icon: Icon(Icons.groups_outlined, size: 18),
        ),
      ],
      selected: {_index},
      onSelectionChanged: (s) => show(s.first),
    ),
  );

  @override
  Widget build(BuildContext context) {
    _opened.add(_index);
    final sw = _switcher();
    return IndexedStack(
      index: _index,
      children: [
        _opened.contains(0)
            ? ChatHubScreen(onSelectTab: widget.onSelectTab, titleOverride: sw)
            : const SizedBox.shrink(),
        _opened.contains(1)
            ? CommunitiesScreen(titleOverride: sw)
            : const SizedBox.shrink(),
      ],
    );
  }
}
