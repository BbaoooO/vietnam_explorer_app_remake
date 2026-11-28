import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../core/models/experience_booking.dart';
import '../../core/providers/travel_data.dart';
import 'my_tickets_screen.dart';
import 'vietqr_recipient.dart';

const _brandGreen = Color(0xFF0F4C3A);

typedef _Checkout = ({String id, String day, int minute, int guests});

String _newBookingCode() {
  final random = Random.secure();
  final code = List.generate(
    8,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  return 'VE-${code.toUpperCase()}';
}

class ExperienceBookingScreen extends StatefulWidget {
  const ExperienceBookingScreen({
    super.key,
    required this.offer,
    this.recipient = const VietQrRecipient.fromEnvironment(),
  });

  final BookableExperience offer;
  final VietQrRecipient recipient;

  @override
  State<ExperienceBookingScreen> createState() =>
      _ExperienceBookingScreenState();
}

class _ExperienceBookingScreenState extends State<ExperienceBookingScreen> {
  late DateTime _day = DateUtils.dateOnly(
    vietnamNow().add(const Duration(days: 1)),
  );
  int? _minute;
  int _guests = 1;
  bool _saving = false;
  String? _error;
  _Checkout? _checkout;
  ExperienceBooking? _booking;
  final _bookingCodes = <(String, int, int), String>{};

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(vietnamNow());
    final lastDay = DateUtils.addDaysToDate(today, 90);
    final day = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(today) ? today : _day,
      firstDate: today,
      lastDate: lastDay,
    );
    if (!mounted || day == null) return;
    setState(() {
      _day = day;
      _minute = null;
      _error = null;
    });
  }

  void _openCheckout(int minute) {
    final day = experienceDay(_day);
    if (!isFutureExperienceSlot(day, minute)) {
      setState(() {
        _minute = null;
        _error = 'This time slot has passed. Choose another time.';
      });
      return;
    }

    final key = (day, minute, _guests);
    setState(() {
      _checkout = (
        id: _bookingCodes.putIfAbsent(key, _newBookingCode),
        day: day,
        minute: minute,
        guests: _guests,
      );
      _error = null;
    });
  }

  void _changeBooking() {
    setState(() {
      _checkout = null;
      _error = null;
    });
  }

  Future<void> _confirmDemoCheckout(_Checkout checkout) async {
    if (_saving || _booking != null || checkout != _checkout) return;
    final data = context.read<TravelData>();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ticket = await data.confirmExperienceCheckout(
        id: checkout.id,
        experienceId: widget.offer.id,
        day: checkout.day,
        minute: checkout.minute,
        guests: checkout.guests,
      );
      if (mounted) {
        setState(() {
          _booking = ticket;
          _checkout = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = isFutureExperienceSlot(checkout.day, checkout.minute)
              ? 'Could not save the booking. Tap Check status to try again.'
              : 'This time slot has passed. Change your booking to continue.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final checkout = _checkout;
    final minute = _minute;
    final offer = widget.offer;
    final day = experienceDay(_day);
    final availableSlots = offer.startMinutes
        .where((slot) => isFutureExperienceSlot(day, slot))
        .toList();
    final theme = Theme.of(context);

    return PopScope<void>(
      canPop: !_saving && checkout == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && _checkout != null) _changeBooking();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            booking != null
                ? 'Booking successful'
                : checkout != null
                ? 'VietQR checkout'
                : 'Book an experience',
          ),
        ),
        body: SafeArea(
          child: checkout != null
              ? _VietQrCheckout(
                  checkout: checkout,
                  offer: offer,
                  recipient: widget.recipient,
                  saving: _saving,
                  error: _error,
                  onCheckStatus: () => _confirmDemoCheckout(checkout),
                  onChangeBooking: _changeBooking,
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: booking != null
                      ? [
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Icon(
                              Icons.check_circle,
                              size: 42,
                              color: _brandGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your ticket is saved under Profile → My Tickets.',
                          ),

                          const SizedBox(height: 12),
                          ExperienceTicketCard(bookingId: booking.id),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => Navigator.pop(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: _brandGreen,
                            ),
                            child: const Text('Done'),
                          ),
                        ]
                      : [
                          Text(
                            offer.title,
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${offer.locationLabel} · ${formatTicketVnd(offer.priceVnd)} per person',
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : _pickDay,
                            icon: const Icon(Icons.event_outlined),
                            label: Text(
                              'Booking date · ${formatTicketDay(day)}',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Available time slots (Vietnam time)',
                            style: theme.textTheme.titleMedium,
                          ),
                          if (availableSlots.isEmpty)
                            const Text(
                              'No time slots left today. Choose another date.',
                            ),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final slot in availableSlots)
                                ChoiceChip(
                                  label: Text(formatTicketTime(slot)),
                                  selected: slot == minute,
                                  onSelected: _saving
                                      ? null
                                      : (_) => setState(() {
                                          _minute = slot;
                                          _error = null;
                                        }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: _guests,
                            decoration: const InputDecoration(
                              labelText: 'Number of guests',
                            ),
                            items: [
                              for (
                                var count = 1;
                                count <= offer.maxGuests;
                                count++
                              )
                                DropdownMenuItem(
                                  value: count,
                                  child: Text(
                                    count == 1 ? '1 guest' : '$count guests',
                                  ),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (count) {
                                    if (count != null) {
                                      setState(() => _guests = count);
                                    }
                                  },
                          ),
                          const SizedBox(height: 20),
                          _PaymentSummary(total: offer.priceVnd * _guests),
                          if (_error case final error?) ...[
                            const SizedBox(height: 8),
                            Text(
                              error,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed:
                                _saving ||
                                    minute == null ||
                                    !availableSlots.contains(minute)
                                ? null
                                : () => _openCheckout(minute),
                            style: FilledButton.styleFrom(
                              backgroundColor: _brandGreen,
                            ),
                            child: const Text('Continue to payment'),
                          ),
                        ],
                ),
        ),
      ),
    );
  }
}

class _VietQrCheckout extends StatelessWidget {
  const _VietQrCheckout({
    required this.checkout,
    required this.offer,
    required this.recipient,
    required this.saving,
    required this.error,
    required this.onCheckStatus,
    required this.onChangeBooking,
  });

  final _Checkout checkout;
  final BookableExperience offer;
  final VietQrRecipient recipient;
  final bool saving;
  final String? error;
  final VoidCallback onCheckStatus;
  final VoidCallback onChangeBooking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = offer.priceVnd * checkout.guests;
    final qrImage = recipient.qrImage(
      amountVnd: total,
      bookingReference: checkout.id,
    );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(offer.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          '${formatTicketDay(checkout.day)} · ${formatTicketTime(checkout.minute)}',
        ),
        Text('Guests: ${checkout.guests}'),
        const SizedBox(height: 20),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('VietQR', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  formatTicketVnd(total),
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                if (qrImage != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
                    child: ColoredBox(
                      color: Colors.white,
                      child: SvgPicture.network(
                        qrImage.toString(),
                        width: 230,
                        height: 230,
                        semanticsLabel: 'VietQR bank transfer code',
                        placeholderBuilder: (_) =>
                            const Center(child: Text('Loading VietQR…')),
                        errorBuilder: (_, _, _) => const Center(
                          child: Text(
                            'Could not load VietQR. Check your connection.',
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Text(
                    'VietQR is not configured for this build.',
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 12),
                SelectableText(checkout.id),
                const SizedBox(height: 8),
                const Text(
                  'Demo booking. Do not transfer money. Check status confirms the booking without verifying a payment.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        if (error case final message?) ...[
          const SizedBox(height: 12),
          Text(message, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: saving || qrImage == null ? null : onCheckStatus,
          child: Text(saving ? 'Confirming…' : 'Check status'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: saving ? null : onChangeBooking,
          child: const Text('Change booking'),
        ),
      ],
    );
  }
}

class _PaymentSummary extends StatelessWidget {
  const _PaymentSummary({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFEAF4EF),
    elevation: 0,
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total · ${formatTicketVnd(total)}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _brandGreen,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text('Demo booking. No transfer is required.'),
        ],
      ),
    ),
  );
}
