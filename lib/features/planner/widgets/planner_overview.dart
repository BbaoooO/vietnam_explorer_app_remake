import 'package:flutter/material.dart';

import '../../../core/models/experience_booking.dart';
import '../../../core/models/travel_records.dart';
import '../../../theme/app_theme.dart';
import '../../booking/my_tickets_screen.dart';

class PlannerOverview extends StatelessWidget {
  const PlannerOverview({
    super.key,
    required this.trip,
    required this.activityCount,
    required this.completedCount,
  });

  final Trip? trip;
  final int activityCount;
  final int completedCount;

  @override
  Widget build(BuildContext context) {
    final selected = trip;
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final progress = activityCount == 0 ? 0.0 : completedCount / activityCount;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF123D32), Color(0xFF1B5B47)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.route_outlined, color: Color(0xFFBDE4CE)),
              const SizedBox(width: 10),
              Text(
                'Trip planner',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: const Color(0xFFBDE4CE),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            selected?.title ?? 'Plan your next trip',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (selected == null)
            const Text(
              'Create a trip to start building your itinerary.',
              style: TextStyle(color: Color(0xFFE1F1E8)),
            )
          else ...[
            Text(
              '${dates.formatShortDate(DateTime.parse(selected.startDay))} – '
              '${dates.formatShortDate(DateTime.parse(selected.endDay))}',
              style: const TextStyle(color: Color(0xFFE1F1E8)),
            ),
            const SizedBox(height: 16),
            Text(
              '$completedCount of $activityCount activities completed',
              style: theme.textTheme.labelLarge?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: progress),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                semanticsLabel: 'Itinerary progress',
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
                color: const Color(0xFFA5E4BB),
                backgroundColor: const Color(0xFF4C7868),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PlannerTicketShelf extends StatelessWidget {
  const PlannerTicketShelf({
    super.key,
    required this.tickets,
    required this.trip,
    required this.busy,
    required this.onAdd,
  });

  final List<ExperienceBooking> tickets;
  final Trip? trip;
  final bool busy;
  final ValueChanged<ExperienceBooking>? onAdd;

  @override
  Widget build(BuildContext context) {
    final selected = trip;
    final addTicket = onAdd;
    final ready = selected == null
        ? const <ExperienceBooking>[]
        : tickets.where((ticket) => ticket.fits(selected)).toList();
    final outside = selected == null
        ? tickets
        : tickets.where((ticket) => !ticket.fits(selected)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Available tickets',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (ready.isEmpty) ...[
          const SizedBox(height: 4),
          Text(
            tickets.isEmpty
                ? 'Unlinked tickets from My Tickets will appear here.'
                : selected == null
                ? 'Create a trip to add a ticket to your itinerary.'
                : 'None of your unlinked tickets match this trip’s dates.',
            style: TextStyle(color: context.inkMuted),
          ),
        ],
        if (tickets.isNotEmpty) const SizedBox(height: 10),
        for (final ticket in ready)
          _TicketRow(
            ticket: ticket,
            onAdd: busy || addTicket == null ? null : () => addTicket(ticket),
          ),
        if (selected == null)
          for (final ticket in outside) _TicketRow(ticket: ticket)
        else if (outside.isNotEmpty)
          ExpansionTile(
            key: ValueKey(selected.id),
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text('Outside trip dates (${outside.length})'),
            children: [
              for (final ticket in outside) _TicketRow(ticket: ticket),
            ],
          ),
      ],
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.ticket, this.onAdd});

  final ExperienceBooking ticket;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = MaterialLocalizations.of(
      context,
    ).formatShortDate(DateTime.parse(ticket.day));
    return Card(
      color: context.surfaceBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.hairline),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.softBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(
                  Icons.confirmation_number_outlined,
                  color: context.brand,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ticket.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 3),
                  Text(
                    '$date · ${formatTicketTime(ticket.minute)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}
