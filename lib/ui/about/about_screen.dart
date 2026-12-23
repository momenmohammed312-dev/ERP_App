import 'package:flutter/material.dart';
import 'package:pos_offline_desktop/l10n/l10n.dart';
import 'package:pos_offline_desktop/widgets/brand/madar_contact_dialog.dart';
import 'package:pos_offline_desktop/widgets/brand/madar_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF0D1117) : MadarColors.lightBgApp;
    final cardBg = isDark ? const Color(0xFF161B22) : Colors.white;
    final borderColor = isDark ? const Color(0xFF30363D) : MadarColors.lightBorder;
    final accent = isDark ? MadarColors.gold : MadarColors.lightPrimary;
    final muted = isDark ? Colors.white60 : MadarColors.lightTextSecondary;

    return Scaffold(
        backgroundColor: scaffoldBg,
        appBar: AppBar(
          backgroundColor: cardBg,
          foregroundColor: isDark ? Colors.white : MadarColors.lightTextPrimary,
          title: Text(
            context.l10n.about_madar_app_bar,
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 12),
              const MadarOrbitLogo(size: 72),
              const SizedBox(height: 14),
              Text(
                context.l10n.brand_compact_title,
                style: TextStyle(
                  color: accent,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.about_tagline(context.l10n.madar_version_label),
                style: TextStyle(color: muted, fontSize: 14),
              ),
              const SizedBox(height: 28),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    _buildCard(
                      context,
                      cardBg,
                      borderColor,
                      accent,
                      context.l10n.overview_title,
                      context.l10n.overview_body,
                    ),
                    _buildCard(
                      context,
                      cardBg,
                      borderColor,
                      accent,
                      context.l10n.features_title,
                      context.l10n.features_body,
                    ),
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.contact_and_support_title,
                            style: TextStyle(
                              color: accent,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          buildMadarContactInlineBox(context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.copyright_notice(kMadarDeveloperName),
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                'Developed By $kMadarDeveloperName',
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    Color cardBg,
    Color borderColor,
    Color accent,
    String title,
    String content,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            content.trim(),
            style: TextStyle(
              color: isDark ? Colors.white70 : MadarColors.lightTextPrimary,
              fontSize: 13,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}
