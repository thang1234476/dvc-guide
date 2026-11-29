import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../enums/procedure_enums.dart';

/// Reusable status chip supporting administrative levels, document status, and required badges.
class StatusChip extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final IconData? icon;

  const StatusChip({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.borderColor,
    this.icon,
  });

  /// Factory for Administrative Level (CapCoQuan)
  factory StatusChip.administrativeLevel(BuildContext context, CapCoQuan level) {
    final theme = Theme.of(context);
    return StatusChip(
      label: level.displayName,
      backgroundColor: theme.colorScheme.secondaryContainer,
      textColor: theme.colorScheme.onSecondaryContainer,
      icon: Icons.account_balance_outlined,
    );
  }

  /// Factory for Legal Document Validity (TrangThaiHieuLuc)
  factory StatusChip.legalValidity(BuildContext context, TrangThaiHieuLuc status) {
    switch (status) {
      case TrangThaiHieuLuc.conHieuLuc:
        return StatusChip(
          label: AppStrings.statusValid,
          backgroundColor: AppColors.successContainer,
          textColor: AppColors.success,
          icon: Icons.check_circle_outline,
        );
      case TrangThaiHieuLuc.hetHieuLuc:
        return StatusChip(
          label: AppStrings.statusInvalid,
          backgroundColor: AppColors.errorContainer,
          textColor: AppColors.error,
          icon: Icons.cancel_outlined,
        );
      case TrangThaiHieuLuc.chuaXacMinh:
        return StatusChip(
          label: AppStrings.statusUnverified,
          backgroundColor: AppColors.warningContainer,
          textColor: AppColors.warning,
          icon: Icons.help_outline,
        );
    }
  }

  /// Factory for Case Tracking Status (TrangThaiHoSo)
  /// Đang chuẩn bị = vàng nhạt viền vàng đậm, Đã nộp = đỏ nhạt/primaryContainer, Hoàn thành = xanh lá dịu
  factory StatusChip.caseStatus(BuildContext context, TrangThaiHoSo status) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    switch (status) {
      case TrangThaiHoSo.dangChuanBi:
        return StatusChip(
          label: status.displayName,
          backgroundColor: isDark ? const Color(0xFF5A2A25) : const Color(0xFFFBDAD5),
          textColor: isDark ? const Color(0xFFFBDAD5) : const Color(0xFFA3180F),
          borderColor: isDark ? const Color(0xFF7A241D) : AppColors.cardBorder,
          icon: Icons.hourglass_top_rounded,
        );
      case TrangThaiHoSo.daNop:
        return StatusChip(
          label: status.displayName,
          backgroundColor: theme.colorScheme.primaryContainer,
          textColor: theme.colorScheme.onPrimaryContainer,
          icon: Icons.send_rounded,
        );
      case TrangThaiHoSo.dangXuLy:
        return StatusChip(
          label: status.displayName,
          backgroundColor: theme.colorScheme.primaryContainer,
          textColor: theme.colorScheme.onPrimaryContainer,
          icon: Icons.sync_rounded,
        );
      case TrangThaiHoSo.canBoSung:
        return StatusChip(
          label: status.displayName,
          backgroundColor: theme.colorScheme.errorContainer,
          textColor: theme.colorScheme.onErrorContainer,
          icon: Icons.warning_amber_rounded,
        );
      case TrangThaiHoSo.daNhanKetQua:
        return StatusChip(
          label: status.displayName,
          backgroundColor: AppColors.successContainer,
          textColor: AppColors.success,
          icon: Icons.task_alt_rounded,
        );
    }
  }

  /// Factory for Paper Status (TrangThaiGiayTo)
  /// Đã có: nền #E4F1E6, chữ #2E6B3A (xanh lá dịu)
  /// Chưa có: nền #FBDAD5, chữ #A3180F (đỏ nhạt)
  /// Chưa rõ: nền #F6F1EE, chữ #6E5B57 (trung tính ấm)
  factory StatusChip.paperStatus(BuildContext context, TrangThaiGiayTo status) {
    switch (status) {
      case TrangThaiGiayTo.daCo:
        return StatusChip(
          label: status.displayName,
          backgroundColor: AppColors.successContainer,
          textColor: AppColors.success,
          icon: Icons.check_circle_outline,
        );
      case TrangThaiGiayTo.chuaCo:
        return StatusChip(
          label: status.displayName,
          backgroundColor: AppColors.primaryContainer,
          textColor: AppColors.error,
          icon: Icons.cancel_outlined,
        );
      case TrangThaiGiayTo.chuaRo:
        return StatusChip(
          label: status.displayName,
          backgroundColor: AppColors.infoContainer,
          textColor: AppColors.info,
          icon: Icons.help_outline,
        );
    }
  }

  /// Factory for Requirement Badge (batBuoc: bool?)
  /// NULL returns an empty SizedBox per strict legal null semantics!
  static Widget requirementBadge(BuildContext context, bool? isRequired) {
    if (isRequired == null) {
      return const SizedBox.shrink();
    }
    if (isRequired) {
      return StatusChip(
        label: AppStrings.requiredBadge,
        backgroundColor: AppColors.errorContainer,
        textColor: AppColors.error,
      );
    } else {
      return StatusChip(
        label: AppStrings.optionalBadge,
        backgroundColor: AppColors.infoContainer,
        textColor: AppColors.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: borderColor != null ? Border.all(color: borderColor!, width: 1.0) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 13,
              color: textColor,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}
