import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../view_model/auth_cubit.dart';

class RoleContainer extends StatelessWidget {
  const RoleContainer({
    super.key,
    required this.path,
    required this.desc,
    required this.type,
  });

  final String path;
  final String type;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final isCustomer = type == 'Customer';
    final accent = isCustomer
        ? const Color(0xFF55B98A)
        : AppColors.primaryGold;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(25),
        onTap: () => context.read<AuthCubit>().selectRole(type),
        child: Ink(
          height: 190,
          decoration: BoxDecoration(
            color: const Color(0xFF121D22),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: accent.withValues(alpha: .42), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
            child: Row(
              children: [
                Container(
                  width: 116,
                  height: 146,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset(path, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        context.tr(isCustomer ? 'Customer' : 'Staff Member'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFF5F7F6),
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(desc),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFA7B2AF),
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          Text(
                            context.tr('Continue'),
                            style: TextStyle(
                              color: accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded,
                              color: accent, size: 17),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 3),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.arrow_forward_rounded,
                      color: accent, size: 21),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
