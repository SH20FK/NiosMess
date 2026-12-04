import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/features/chats/application/create_group_controller.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class CreateGroupDetailsScreen extends ConsumerStatefulWidget {
  const CreateGroupDetailsScreen({super.key});

  @override
  ConsumerState<CreateGroupDetailsScreen> createState() =>
      _CreateGroupDetailsScreenState();
}

class _CreateGroupDetailsScreenState
    extends ConsumerState<CreateGroupDetailsScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final draft = ref.read(createGroupControllerProvider).draft;
    _nameController.text = draft.name;
    _descController.text = draft.description;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _handleCreate() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    HapticService.tap();
    final notifier = ref.read(createGroupControllerProvider.notifier);
    notifier.setName(_nameController.text);
    notifier.setDescription(_descController.text);

    final result = await notifier.submit();
    if (!mounted) return;

    if (result != null && result.chatId > 0) {
      if (result.hasMemberFailures) {
        AppToast.showInfo(
          context,
          context.l10n.composeGroupPartialMembers,
        );
      } else {
        AppToast.showSuccess(context, context.l10n.groupCreatedGroup);
      }
      notifier.reset();
      context.go('/chat/${result.chatId}');
    } else {
      final CreateGroupState failed = ref.read(createGroupControllerProvider);
      AppToast.showError(
        context,
        failed.error == CreateGroupError.nameTooShort
            ? context.l10n.composeGroupNameTooShort
            // The toast words a known exception itself.
            : failed.cause ?? context.l10n.composeGroupFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final groupState = ref.watch(createGroupControllerProvider);
    final groupNotifier = ref.read(createGroupControllerProvider.notifier);
    final draft = groupState.draft;
    final bool isWide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;

    Widget content = Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        children: <Widget>[
          // Header Squircle Avatar + Name Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Group Avatar Placeholder (Squircle M3E)
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
                child: Icon(
                  Icons.group_rounded,
                  size: 32,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              // Name text field
              Expanded(
                child: TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  maxLength: 64,
                  decoration: InputDecoration(
                    labelText: context.l10n.composeGroupNameLabel,
                    hintText: context.l10n.composeNameHint,
                    counterText: '',
                    filled: true,
                    fillColor: scheme.surfaceContainerHigh,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.length < 2) {
                      return context.l10n.composeMinChars(2);
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Description field
          TextFormField(
            controller: _descController,
            maxLines: 3,
            maxLength: 255,
            decoration: InputDecoration(
              labelText: context.l10n.groupDescriptionGroupLabel,
              hintText: context.l10n.groupDescriptionGroupHint,
              filled: true,
              fillColor: scheme.surfaceContainerHigh,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Privacy Settings Tile
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.l10n.composeGroupType,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: <ButtonSegment<bool>>[
                    ButtonSegment<bool>(
                      value: false,
                      label: Text(context.l10n.composeGroupPublic),
                      icon: const Icon(Icons.public_rounded, size: 18),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text(context.l10n.composeGroupPrivate),
                      icon: const Icon(Icons.lock_outline_rounded, size: 18),
                    ),
                  ],
                  selected: <bool>{draft.isPrivate},
                  onSelectionChanged: (selection) {
                    HapticService.selection();
                    groupNotifier.setIsPrivate(selection.first);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  draft.isPrivate
                      ? context.l10n.composeGroupPrivateHint
                      : context.l10n.composeGroupPublicHint,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Selected Members Preview Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                context.l10n.composeMembersCount(draft.memberCount),
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              TextButton.icon(
                onPressed: () => context.pop(),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(context.l10n.chatEdit),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (draft.selectedMembers.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int index = 0;
                      index < draft.selectedMembers.length;
                      index++) ...<Widget>[
                    if (index > 0) const Divider(height: 1, indent: 64),
                    Builder(
                      builder: (BuildContext context) {
                        final member = draft.selectedMembers[index];
                        return ListTile(
                          dense: true,
                          leading: PulseAvatar(
                            avatarUrl: member.avatarUrl,
                            name: member.displayName,
                            radius: 18,
                          ),
                          title: Text(
                            member.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: member.username.isNotEmpty
                              ? Text(
                                  '@${member.username}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
                  ],
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              child: Text(
                context.l10n.composeNoMembersHint,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 32),

          // Submit Button
          FilledButton(
            onPressed: groupState.isSubmitting ? null : _handleCreate,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.full),
              ),
            ),
            child: groupState.isSubmitting
                ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: AppLoadingIndicator(size: 24),
                  )
                : Text(
                    context.l10n.composeCreateGroup,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
    );

    if (isWide) {
      content = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Card(
            margin: const EdgeInsets.all(24),
            elevation: 0,
            color: scheme.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.xl),
              side: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.2),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.xl),
              child: content,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: Text(context.l10n.composeGroupDetailsTitle),
      ),
      body: content,
    );
  }
}
