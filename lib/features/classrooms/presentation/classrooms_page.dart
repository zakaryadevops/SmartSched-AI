import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../models/classroom.dart';
import '../../models/schedule_config.dart';
import '../../scheduling/presentation/providers/app_providers.dart';

class ClassroomsPage extends ConsumerWidget {
  const ClassroomsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Classroom Management',
            subtitle: 'Configure lecture halls, laboratories, seating capacities, and room availability.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openClassroomDialog(
                  context,
                  existing: state.classrooms,
                  onSave: controller.saveClassroom,
                ),
                icon: const Icon(Icons.add_business_outlined, size: 18),
                label: const Text('Add Classroom'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (state.classrooms.isEmpty)
            Card(
              child: EmptyStateView(
                icon: Icons.meeting_room_outlined,
                title: 'No classrooms added',
                message: 'Add lecture rooms and laboratories with seating capacities.',
              ),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.sizeOf(context).width > 1100
                        ? 780
                        : 620,
                  ),
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Room')),
                      DataColumn(label: Text('Building')),
                      DataColumn(label: Text('Type')),
                      DataColumn(label: Text('Capacity')),
                      DataColumn(label: Text('Availability')),
                      DataColumn(label: Text('Actions')),
                    ],
                    rows: [
                      for (final room in state.classrooms)
                        DataRow(
                          cells: [
                            DataCell(
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    room.code,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    room.name,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(Text(room.building)),
                            DataCell(
                              StatusBadge(
                                label: room.type.label,
                                tone: room.isLab
                                    ? BadgeTone.info
                                    : BadgeTone.primary,
                                icon: room.isLab
                                    ? Icons.computer_outlined
                                    : Icons.school_outlined,
                              ),
                            ),
                            DataCell(Text('${room.capacity} seats')),
                            DataCell(
                              TextButton.icon(
                                onPressed: () => _openRoomAvailabilityDialog(
                                  context,
                                  room: room,
                                  config: state.config,
                                  onSave: controller.saveClassroom,
                                ),
                                icon: const Icon(
                                  Icons.event_busy_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  room.unavailableSlots.isEmpty
                                      ? 'All available'
                                      : '${room.unavailableSlots.length} blocked',
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit Room',
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 19,
                                    ),
                                    onPressed: () => _openClassroomDialog(
                                      context,
                                      room: room,
                                      existing: state.classrooms,
                                      onSave: controller.saveClassroom,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete Room',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 19,
                                      color: AppTheme.danger,
                                    ),
                                    onPressed: () async {
                                      final ok = await showConfirmDialog(
                                        context,
                                        title: 'Delete Classroom?',
                                        message:
                                            'Delete ${room.code} (${room.name})? Scheduled entries using this room will be removed.',
                                      );
                                      if (ok) {
                                        await controller.deleteClassroom(
                                          room.id,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openClassroomDialog(
    BuildContext context, {
    Classroom? room,
    required List<Classroom> existing,
    required Future<void> Function(Classroom) onSave,
  }) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(text: room?.code ?? '');
    final nameCtrl = TextEditingController(text: room?.name ?? '');
    final buildingCtrl = TextEditingController(
      text: room?.building ?? 'Academic Block A',
    );
    final capCtrl = TextEditingController(
      text: (room?.capacity ?? 45).toString(),
    );
    var type = room?.type ?? ClassroomType.lecture;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(room == null ? 'Add Classroom' : 'Edit Classroom'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Room Code *',
                            hintText: 'R-103 or LAB-3',
                          ),
                          validator: (v) {
                            final code = v?.trim() ?? '';
                            if (code.length < 2) return 'Required';
                            final dup = existing.any(
                              (r) =>
                                  r.id != room?.id &&
                                  r.code.toLowerCase() == code.toLowerCase(),
                            );
                            if (dup) return 'Duplicate code';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: capCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Capacity *',
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 5 || n > 500) return '5–500';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Room Name *',
                      hintText: 'e.g., Networking Lab',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Room name is required.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: buildingCtrl,
                    decoration: const InputDecoration(labelText: 'Building'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ClassroomType>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Room Type *'),
                    items: const [
                      DropdownMenuItem(
                        value: ClassroomType.lecture,
                        child: Text('Lecture Classroom'),
                      ),
                      DropdownMenuItem(
                        value: ClassroomType.lab,
                        child: Text('Laboratory Room'),
                      ),
                    ],
                    onChanged: (v) =>
                        setState(() => type = v ?? ClassroomType.lecture),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                await onSave(
                  Classroom(
                    id: room?.id ?? IdGenerator.nextId('rm'),
                    code: codeCtrl.text.trim().toUpperCase(),
                    name: nameCtrl.text.trim(),
                    building: buildingCtrl.text.trim().isEmpty
                        ? 'Academic Block'
                        : buildingCtrl.text.trim(),
                    capacity: int.parse(capCtrl.text.trim()),
                    type: type,
                    unavailableSlots: room?.unavailableSlots ?? const {},
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Room'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRoomAvailabilityDialog(
    BuildContext context, {
    required Classroom room,
    required ScheduleConfig config,
    required Future<void> Function(Classroom) onSave,
  }) async {
    final blocked = Set<String>.from(room.unavailableSlots);
    final slots = config.teachableSlots;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Room Availability • ${room.code}'),
          content: SizedBox(
            width: 680,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 12,
                horizontalMargin: 8,
                columns: [
                  const DataColumn(label: Text('Slot')),
                  for (final d in config.workingDays)
                    DataColumn(label: Text(d.substring(0, 3))),
                ],
                rows: [
                  for (final slot in slots)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            slot.label,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        for (final day in config.workingDays)
                          DataCell(
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                final key = Classroom.slotKey(
                                  day,
                                  slot.slotIndex,
                                );
                                setState(() {
                                  if (blocked.contains(key)) {
                                    blocked.remove(key);
                                  } else {
                                    blocked.add(key);
                                  }
                                });
                              },
                              child: Container(
                                width: 64,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      blocked.contains(
                                        Classroom.slotKey(day, slot.slotIndex),
                                      )
                                      ? AppTheme.dangerSoft
                                      : AppTheme.successSoft,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        blocked.contains(
                                          Classroom.slotKey(
                                            day,
                                            slot.slotIndex,
                                          ),
                                        )
                                        ? AppTheme.danger.withValues(alpha: 0.4)
                                        : AppTheme.success.withValues(
                                            alpha: 0.4,
                                          ),
                                  ),
                                ),
                                child: Icon(
                                  blocked.contains(
                                        Classroom.slotKey(day, slot.slotIndex),
                                      )
                                      ? Icons.block
                                      : Icons.check,
                                  size: 15,
                                  color:
                                      blocked.contains(
                                        Classroom.slotKey(day, slot.slotIndex),
                                      )
                                      ? AppTheme.danger
                                      : AppTheme.success,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setState(() => blocked.clear()),
              child: const Text('Clear All'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await onSave(room.copyWith(unavailableSlots: blocked));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Availability'),
            ),
          ],
        ),
      ),
    );
  }
}
