import 'package:fl_clash/tutu/tutu_config.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import 'card.dart';

/// 仪表盘「续费」卡片：点击后用系统默认浏览器打开网站的购买/续费页面。
class RenewCard extends StatelessWidget {
  const RenewCard({super.key});

  Future<void> _open() async {
    try {
      await launchUrl(
        Uri.parse(tutuRenewUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final mobile = !density.isDesktop;
    if (!mobile) {
      // 桌面版：一行高的横条，放在仪表盘「配置」卡片下方。
      return DashboardCard(
        semanticLabel: '续费',
        onTap: _open,
        child: Center(
          child: DashboardCardHeader(
            glyph: AppGlyphs.bolt,
            title: '续费',
            chevron: true,
            trailing: [
              Text(
                '前往官网购买或续费套餐',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.label(context),
              ),
            ],
          ),
        ),
      );
    }
    return DashboardCard(
      semanticLabel: '续费',
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          const DashboardCardHeader(
            glyph: AppGlyphs.bolt,
            title: '续费',
            chevron: true,
          ),
          SizedBox(height: mobile ? 12 : 10),
          Text(
            '前往官网购买或续费套餐',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardText.label(context),
          ),
        ],
      ),
    );
  }
}
