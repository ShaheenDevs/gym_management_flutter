import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/member_repository.dart';
import 'package:stacked/stacked.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../common/app_theme.dart';
import 'members_viewmodel.dart';

class MembersView extends StackedView<MembersViewModel> {
  const MembersView({super.key});

  @override
  Widget builder(
    BuildContext context,
    MembersViewModel viewModel,
    Widget? child,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canManage = locator<AuthSessionService>().can(
      AppPermission.manageMembers,
    );

    if (!canManage) {
      return const Scaffold(
        body: Center(
          child: Text('You do not have permission to manage members.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Members'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: viewModel.isBusy ? null : viewModel.initialise,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMemberDialog(context, viewModel),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add member'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF211D3B),
                    Color(0xFF332442),
                    Color(0xFF202D4C),
                  ]
                : const [
                    Color(0xFFD9D2FF),
                    Color(0xFFF4D5F0),
                    Color(0xFFD5E3FF),
                  ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: TextField(
                  onChanged: viewModel.search,
                  decoration: InputDecoration(
                    hintText: 'Search name, phone or member code',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.white.withValues(alpha: 0.78),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: SegmentedButton<MemberStatusFilter>(
                  segments: const [
                    ButtonSegment(
                      value: MemberStatusFilter.active,
                      label: Text('Active'),
                    ),
                    ButtonSegment(
                      value: MemberStatusFilter.archived,
                      label: Text('Archived'),
                    ),
                    ButtonSegment(
                      value: MemberStatusFilter.all,
                      label: Text('All'),
                    ),
                  ],
                  selected: {viewModel.statusFilter},
                  onSelectionChanged: (selection) =>
                      viewModel.setStatusFilter(selection.first),
                ),
              ),
              Expanded(
                child: viewModel.isBusy && viewModel.members.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : viewModel.errorMessage != null
                    ? Center(child: Text(viewModel.errorMessage!))
                    : viewModel.members.isEmpty
                    ? const _EmptyMembers()
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: viewModel.members.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final member = viewModel.members[index];
                          return Card(
                            elevation: 0,
                            color: isDark
                                ? const Color(
                                    0xFF302B49,
                                  ).withValues(alpha: 0.82)
                                : Colors.white.withValues(alpha: 0.78),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: Colors.white.withValues(
                                  alpha: isDark ? 0.12 : 0.75,
                                ),
                              ),
                            ),
                            child: ListTile(
                              onTap: () => _showMemberProfile(
                                context,
                                viewModel,
                                member,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.lavender.withValues(
                                  alpha: 0.25,
                                ),
                                child: Text(
                                  member.fullName.isEmpty
                                      ? '?'
                                      : member.fullName[0].toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              title: Text(
                                member.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                '${member.memberCode} • ${member.phone}\n${member.gender ?? 'Gender not set'} • ${member.dateOfBirth == null ? 'DOB not set' : '${member.dateOfBirth!.day}/${member.dateOfBirth!.month}/${member.dateOfBirth!.year}'}\n${member.status.toUpperCase()}',
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) async {
                                  if (value == 'download') {
                                    await _showMemberCardDialog(
                                      context,
                                      member,
                                    );
                                  } else if (value == 'edit') {
                                    await _showMemberDialog(
                                      context,
                                      viewModel,
                                      member: member,
                                    );
                                  } else if (value == 'archive') {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (dialogContext) => AlertDialog(
                                        title: const Text('Archive member?'),
                                        content: Text(
                                          'Archive ${member.fullName}? '
                                          'Their history will remain stored.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(
                                              dialogContext,
                                              false,
                                            ),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dialogContext,
                                              true,
                                            ),
                                            child: const Text('Archive'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed == true) {
                                      await viewModel.archiveMember(member.id);
                                    }
                                  } else if (value == 'activate') {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (dialogContext) => AlertDialog(
                                        title: const Text('Activate member?'),
                                        content: Text(
                                          'Move ${member.fullName} back to the active members list?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(
                                              dialogContext,
                                              false,
                                            ),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dialogContext,
                                              true,
                                            ),
                                            child: const Text('Activate'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed == true && context.mounted) {
                                      await viewModel.activateMember(member.id);
                                    }
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'download',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.download_rounded),
                                      title: Text('Download member card'),
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit member'),
                                  ),
                                  if (member.status == 'active')
                                    const PopupMenuItem(
                                      value: 'archive',
                                      child: Text('Archive member'),
                                    )
                                  else
                                    const PopupMenuItem(
                                      value: 'activate',
                                      child: Text('Activate member'),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMemberProfile(
    BuildContext context,
    MembersViewModel viewModel,
    Member member,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => FutureBuilder<MemberHistory>(
        future: viewModel.getMemberHistory(member.id),
        builder: (context, snapshot) {
          final history = snapshot.data;
          return AlertDialog(
            title: Text(member.fullName),
            content: SizedBox(
              width: 520,
              child: snapshot.connectionState != ConnectionState.done
                  ? const Center(child: CircularProgressIndicator())
                  : snapshot.hasError
                  ? const Text('Member history could not be loaded.')
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Column(
                              children: [
                                QrImageView(
                                  data: member.memberCode,
                                  version: QrVersions.auto,
                                  size: 180,
                                  backgroundColor: Colors.white,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  member.memberCode,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                          Text('Member code: ${member.memberCode}'),
                          Text('Status: ${member.status.toUpperCase()}'),
                          Text('Phone: ${member.phone}'),
                          Text('Email: ${member.email ?? 'Not set'}'),
                          Text('Address: ${member.address ?? 'Not set'}'),
                          Text('Gender: ${member.gender ?? 'Not set'}'),
                          Text(
                            'Date of birth: ${member.dateOfBirth?.toLocal().toString().split(' ').first ?? 'Not set'}',
                          ),
                          Text(
                            'Emergency contact: ${member.emergencyContactName ?? 'Not set'}',
                          ),
                          Text(
                            'Emergency phone: ${member.emergencyContactPhone ?? 'Not set'}',
                          ),
                          Text(
                            'Registered: ${member.registrationDate.toLocal().toString().split(' ').first}',
                          ),
                          Text('Notes: ${member.notes ?? 'None'}'),
                          const Divider(height: 28),
                          Text(
                            'Subscriptions (${history!.subscriptions.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (history.subscriptions.isEmpty)
                            const Text('No subscription records yet.')
                          else
                            ...history.subscriptions.map(
                              (item) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Subscription #${item.id} • ${item.status}',
                                ),
                                subtitle: Text(
                                  '${item.startDate.toLocal().toString().split(' ').first} – ${item.endDate.toLocal().toString().split(' ').first}',
                                ),
                              ),
                            ),
                          Text(
                            'Payments (${history.payments.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (history.payments.isEmpty)
                            const Text('No payment records yet.')
                          else
                            ...history.payments.map(
                              (item) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Payment #${item.id} • ${item.status}',
                                ),
                                subtitle: Text(
                                  '${item.amountMinorUnits} minor units • ${item.paymentMethod} • ${item.paidAt.toLocal().toString().split(' ').first}',
                                ),
                              ),
                            ),
                          Text(
                            'Attendance (${history.attendance.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (history.attendance.isEmpty)
                            const Text('No attendance records yet.')
                          else
                            ...history.attendance.map(
                              (item) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Check-in • ${item.checkInAt.toLocal()}',
                                ),
                                subtitle: Text(
                                  item.checkOutAt == null
                                      ? 'Not checked out'
                                      : 'Check-out • ${item.checkOutAt!.toLocal()}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showMemberCardDialog(
    BuildContext context,
    Member member,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _MemberCardDialog(member: member),
    );
  }

  Future<void> _showMemberDialog(
    BuildContext context,
    MembersViewModel viewModel, {
    Member? member,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _MemberFormDialog(viewModel: viewModel, member: member),
    );
    if (result == true) {
      await viewModel.initialise();
    }
  }

  @override
  MembersViewModel viewModelBuilder(BuildContext context) => MembersViewModel();

  @override
  void onViewModelReady(MembersViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _MemberCardDialog extends StatefulWidget {
  const _MemberCardDialog({required this.member});

  final Member member;

  @override
  State<_MemberCardDialog> createState() => _MemberCardDialogState();
}

class _MemberCardDialogState extends State<_MemberCardDialog> {
  final _cardKey = GlobalKey();
  bool _isSaving = false;
  String? _errorMessage;

  Future<void> _downloadCard() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final renderObject = _cardKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('The member card is not ready to export.');
      }

      final image = await renderObject.toImage(pixelRatio: 300 / 101.6);
      final imageData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (imageData == null) {
        throw StateError('The member card image could not be created.');
      }

      final memberCode = widget.member.memberCode.replaceAll(
        RegExp(r'[^A-Za-z0-9_-]'),
        '_',
      );
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save member card',
        fileName: '${memberCode}_member_card.png',
        type: FileType.custom,
        allowedExtensions: ['png'],
        bytes: imageData.buffer.asUint8List(
          imageData.offsetInBytes,
          imageData.lengthInBytes,
        ),
      );
      if (!mounted) return;
      if (path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Member card saved as a PNG image.')),
        );
        Navigator.of(context).pop();
      } else {
        setState(() => _isSaving = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not save the member card: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Member card'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: MediaQuery.sizeOf(context).width - 80,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  key: _cardKey,
                  child: _MemberIdCard(member: widget.member),
                ),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _isSaving ? null : _downloadCard,
          icon: _isSaving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_rounded),
          label: const Text('Download PNG'),
        ),
      ],
    );
  }
}

class _MemberIdCard extends StatelessWidget {
  const _MemberIdCard({required this.member});

  final Member member;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 342.4,
      height: 215.92,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF40386F), Color(0xFF76548C), Color(0xFFB36B87)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'GYM MEMBERSHIP',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const Spacer(),
                Text(
                  member.fullName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  member.memberCode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '${member.phone}  •  ${member.status.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              data: member.memberCode,
              version: QrVersions.auto,
              size: 112,
              backgroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyMembers extends StatelessWidget {
  const _EmptyMembers();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_2_rounded, size: 54),
            SizedBox(height: 12),
            Text(
              'No members found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 5),
            Text('Add your first member or change the search.'),
          ],
        ),
      ),
    );
  }
}

class _MemberFormDialog extends StatefulWidget {
  const _MemberFormDialog({required this.viewModel, this.member});

  final MembersViewModel viewModel;
  final Member? member;

  @override
  State<_MemberFormDialog> createState() => _MemberFormDialogState();
}

class _MemberFormDialogState extends State<_MemberFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _emergencyName;
  late final TextEditingController _emergencyPhone;
  late final TextEditingController _notes;
  String? _gender;
  DateTime? _dateOfBirth;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final member = widget.member;
    _name = TextEditingController(text: member?.fullName ?? '');
    _phone = TextEditingController(text: member?.phone ?? '');
    _email = TextEditingController(text: member?.email ?? '');
    _address = TextEditingController(text: member?.address ?? '');
    _emergencyName = TextEditingController(
      text: member?.emergencyContactName ?? '',
    );
    _emergencyPhone = TextEditingController(
      text: member?.emergencyContactPhone ?? '',
    );
    _notes = TextEditingController(text: member?.notes ?? '');
    _gender = member?.gender;
    _dateOfBirth = member?.dateOfBirth;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _emergencyName.dispose();
    _emergencyPhone.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.member == null ? 'Add new member' : 'Edit member'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_name, 'Full name', required: true),
                _field(_phone, 'Phone number', required: true),
                _field(_email, 'Email', keyboard: TextInputType.emailAddress),
                _field(_address, 'Address'),
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  decoration: const InputDecoration(labelText: 'Gender'),
                  items: const [
                    DropdownMenuItem(value: 'female', child: Text('Female')),
                    DropdownMenuItem(value: 'male', child: Text('Male')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                    DropdownMenuItem(
                      value: 'prefer_not_to_say',
                      child: Text('Prefer not to say'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _gender = value),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date of birth'),
                  subtitle: Text(
                    _dateOfBirth == null
                        ? 'Not set'
                        : '${_dateOfBirth!.day.toString().padLeft(2, '0')}/${_dateOfBirth!.month.toString().padLeft(2, '0')}/${_dateOfBirth!.year}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Choose date of birth',
                        onPressed: _chooseDateOfBirth,
                        icon: const Icon(Icons.calendar_month_rounded),
                      ),
                      if (_dateOfBirth != null)
                        IconButton(
                          tooltip: 'Clear date of birth',
                          onPressed: () => setState(() => _dateOfBirth = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                ),
                _field(_emergencyName, 'Emergency contact name'),
                _field(_emergencyPhone, 'Emergency contact phone'),
                _field(_notes, 'Notes', maxLines: 3),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.member == null ? 'Save member' : 'Save changes'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                  ? '$label is required'
                  : null
            : null,
      ),
    );
  }

  Future<void> _chooseDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final member = widget.member;
      if (member == null) {
        await widget.viewModel.addMember(
          fullName: _name.text,
          phone: _phone.text,
          email: _email.text,
          address: _address.text,
          gender: _gender,
          dateOfBirth: _dateOfBirth,
          emergencyContactName: _emergencyName.text,
          emergencyContactPhone: _emergencyPhone.text,
          notes: _notes.text,
        );
      } else {
        await widget.viewModel.updateMember(
          member: member,
          fullName: _name.text,
          phone: _phone.text,
          email: _email.text,
          address: _address.text,
          gender: _gender,
          dateOfBirth: _dateOfBirth,
          emergencyContactName: _emergencyName.text,
          emergencyContactPhone: _emergencyPhone.text,
          notes: _notes.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save member: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
