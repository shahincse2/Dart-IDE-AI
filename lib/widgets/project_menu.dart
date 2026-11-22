import 'package:flutter/material.dart';

/// What can be done with a project from the project list.
enum ProjectAction { rename, exportZip, shareZip, delete }

/// The ⋮ menu of a project in the project list.
class ProjectMenu extends StatelessWidget {
  const ProjectMenu({super.key, required this.onSelected});

  final ValueChanged<ProjectAction> onSelected;

  static PopupMenuItem<ProjectAction> _item(
    ProjectAction action,
    IconData icon,
    String title,
  ) {
    return PopupMenuItem(
      value: action,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ProjectAction>(
      tooltip: 'Project options',
      onSelected: onSelected,
      itemBuilder: (context) => [
        _item(ProjectAction.rename, Icons.edit_outlined, 'Rename'),
        _item(ProjectAction.exportZip, Icons.folder_zip_outlined, 'Export as ZIP'),
        _item(ProjectAction.shareZip, Icons.share_outlined, 'Share as ZIP'),
        const PopupMenuDivider(),
        _item(ProjectAction.delete, Icons.delete_outline_rounded, 'Delete'),
      ],
    );
  }
}
