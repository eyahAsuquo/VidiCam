import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:vidicam/core/theme/app_colors.dart';
import 'package:vidicam/core/theme/app_typography.dart';
import 'package:vidicam/core/utils/file_utils.dart';
import 'package:vidicam/core/utils/formatters.dart';
import 'package:vidicam/models/app_settings.dart';
import 'package:vidicam/models/camera_capability.dart';
import 'package:vidicam/models/camera_quality.dart';
import 'package:vidicam/models/dual_camera_layout.dart';
import 'package:vidicam/models/recording_mode.dart';
import 'package:vidicam/services/settings/settings_service.dart';
import 'package:vidicam/services/storage/video_library_service.dart';

class SettingsScreen extends StatefulWidget {
  final SettingsService? settingsService;
  final VideoLibraryService? libraryService;
  final CameraCapability? capability;
  final ValueChanged<AppSettings>? onSettingsChanged;

  const SettingsScreen({
    super.key,
    this.settingsService,
    this.libraryService,
    this.capability,
    this.onSettingsChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsService get _settingsService =>
      widget.settingsService ?? context.read<SettingsService>();

  Future<void> _update(AppSettings newSettings) async {
    await _settingsService.updateSettings(newSettings);
    widget.onSettingsChanged?.call(newSettings);
  }

  @override
  Widget build(BuildContext context) {
    final activeSettingsService =
        widget.settingsService ?? context.watch<SettingsService>();
    final activeLibraryService =
        widget.libraryService ?? context.watch<VideoLibraryService>();
    final settings = activeSettingsService.settings;
    final cap = widget.capability;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settings', style: AppTypography.titleLarge),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Section: Recording Preferences
          _buildSectionHeader('RECORDING PREFERENCES'),
          _buildCard([
            // Default Quality (Default target: 720p at 30 fps)
            ListTile(
              leading: const Icon(Icons.hd_outlined, color: AppColors.accentCyan),
              title: const Text('Default Quality', style: AppTypography.titleMedium),
              subtitle: Text(
                settings.defaultQuality.displayName,
                style: AppTypography.bodyMedium,
              ),
              trailing: DropdownButton<CameraQuality>(
                value: settings.defaultQuality,
                underline: const SizedBox.shrink(),
                dropdownColor: AppColors.surfaceElevated,
                items: CameraQuality.values.map((q) {
                  return DropdownMenuItem(
                    value: q,
                    child: Text(q.shortName, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (q) {
                  if (q != null) {
                    _update(settings.copyWith(defaultQuality: q));
                  }
                },
              ),
            ),
            const Divider(color: AppColors.cardBorder, height: 1),

            // Default Camera Mode
            ListTile(
              leading: const Icon(Icons.flip_camera_android, color: AppColors.iconLight),
              title: const Text('Default Camera Mode', style: AppTypography.titleMedium),
              subtitle: Text(
                settings.defaultMode.displayName,
                style: AppTypography.bodyMedium,
              ),
              trailing: DropdownButton<RecordingMode>(
                value: settings.defaultMode,
                underline: const SizedBox.shrink(),
                dropdownColor: AppColors.surfaceElevated,
                items: RecordingMode.values.map((m) {
                  return DropdownMenuItem(
                    value: m,
                    child: Text(m.displayName, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (m) {
                  if (m != null) {
                    _update(settings.copyWith(defaultMode: m));
                  }
                },
              ),
            ),
            const Divider(color: AppColors.cardBorder, height: 1),

            // Audio Preference
            SwitchListTile(
              secondary: Icon(
                settings.audioEnabled ? Icons.mic : Icons.mic_off,
                color: settings.audioEnabled ? AppColors.accentGreen : AppColors.textMuted,
              ),
              title: const Text('Record Audio', style: AppTypography.titleMedium),
              subtitle: const Text('Capture microphone audio simultaneously', style: AppTypography.bodyMedium),
              value: settings.audioEnabled,
              activeTrackColor: AppColors.recordingRed,
              onChanged: (val) {
                _update(settings.copyWith(audioEnabled: val));
              },
            ),
            const Divider(color: AppColors.cardBorder, height: 1),

            // Default Dual Layout
            ListTile(
              leading: const Icon(Icons.picture_in_picture_alt, color: AppColors.accentCyan),
              title: const Text('Default Dual Layout', style: AppTypography.titleMedium),
              subtitle: Text(
                settings.defaultDualLayout.displayName,
                style: AppTypography.bodyMedium,
              ),
              trailing: DropdownButton<DualCameraLayout>(
                value: settings.defaultDualLayout,
                underline: const SizedBox.shrink(),
                dropdownColor: AppColors.surfaceElevated,
                items: DualCameraLayout.values.map((l) {
                  return DropdownMenuItem(
                    value: l,
                    child: Text(l.shortName, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (l) {
                  if (l != null) {
                    _update(settings.copyWith(defaultDualLayout: l));
                  }
                },
              ),
            ),
          ]),

          const SizedBox(height: 20),

          // Section: Dual-Camera Hardware Diagnostics
          _buildSectionHeader('HARDWARE & CAPABILITIES'),
          _buildCard([
            ListTile(
              leading: Icon(
                (cap?.isDualCameraSupported ?? false)
                    ? Icons.check_circle
                    : Icons.info_outline,
                color: (cap?.isDualCameraSupported ?? false)
                    ? AppColors.accentGreen
                    : AppColors.accentAmber,
              ),
              title: const Text('Concurrent Camera Support', style: AppTypography.titleMedium),
              subtitle: Text(
                (cap?.isDualCameraSupported ?? false)
                    ? 'Supported on this hardware'
                    : 'Unsupported on this device',
                style: AppTypography.bodyMedium.copyWith(
                  color: (cap?.isDualCameraSupported ?? false)
                      ? AppColors.accentGreen
                      : AppColors.accentAmber,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Divider(color: AppColors.cardBorder, height: 1),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDiagnosticRow('Device Model', cap?.deviceModel ?? 'Unknown'),
                  const SizedBox(height: 8),
                  _buildDiagnosticRow('OS Platform', cap?.osVersion ?? 'Unknown'),
                  const SizedBox(height: 8),
                  _buildDiagnosticRow('Concurrent Status', cap?.reason ?? 'Checking...'),
                  if (cap != null && cap.supportedCombinations.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _buildDiagnosticRow(
                      'Camera Combinations',
                      cap.supportedCombinations.join(', '),
                    ),
                  ],
                ],
              ),
            ),
          ]),

          const SizedBox(height: 20),

          // Section: Storage & Housekeeping
          _buildSectionHeader('STORAGE & LIBRARY RECONCILIATION'),
          _buildCard([
            ListTile(
              leading: const Icon(Icons.storage_outlined, color: AppColors.accentCyan),
              title: const Text('Library Storage', style: AppTypography.titleMedium),
              subtitle: Text(
                '${activeLibraryService.recordings.length} completed recordings saved',
                style: AppTypography.bodyMedium,
              ),
              trailing: Text(
                Formatters.formatFileSize(
                  activeLibraryService.recordings.fold(0, (acc, r) => acc + r.fileSizeBytes),
                ),
                style: AppTypography.caption,
              ),
            ),
            const Divider(color: AppColors.cardBorder, height: 1),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined, color: AppColors.textPrimary),
              title: const Text('Reconcile & Clean Orphaned Temp Files', style: AppTypography.titleMedium),
              subtitle: const Text('Scan disk, recover interruptions, free temp space', style: AppTypography.bodyMedium),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final recovered = await FileUtils.cleanOrphanedTempFiles();
                await activeLibraryService.initializeLibrary();
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Reconciliation complete. ${recovered.length} recovered file(s).',
                      ),
                    ),
                  );
                }
              },
            ),
          ]),

          const SizedBox(height: 20),

          // App Info
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Column(
                children: [
                  Text(
                    'VidiCam v1.0.0',
                    style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cross-Platform Dual-Camera Video Pipeline • 100% Offline',
                    style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: AppTypography.badge.copyWith(color: AppColors.textMuted),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildDiagnosticRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(
            label,
            style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTypography.caption.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
