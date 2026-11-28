import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ExplorerAppBar extends StatelessWidget implements PreferredSizeWidget{
  const ExplorerAppBar({super.key});


@override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: context.pageBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0, // xóa bóng đổ
      title:Row(
        children: [
          Icon(Icons.location_on,
          color: context.brand,
          size: 28,
          ),
          const SizedBox(width: 8), // khoảng cách giữa icon và text
          Flexible(
            child: Text(
              'Vietnam Explorer',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.brand,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      )
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
